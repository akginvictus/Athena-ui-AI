// CPU-first local text inference, no network or tool interfaces.
#include <jni.h>
#include <llama.h>
#include <algorithm>
#include <atomic>
#include <chrono>
#include <memory>
#include <mutex>
#include <string>
#include <vector>
#include <stdexcept>
#include "prefix_cache.h"

namespace {
std::atomic<bool> stopped{false};
std::mutex lock;
llama_model * model = nullptr;
std::string loaded;
bool initialized = false;
int offloadLayers=0;
llama_context *cached = nullptr;
std::vector<llama_token> cachedTokens;
std::string cachedScope;
int cachedCapacity=0, cachedThreads=0;
void clearCache(){if(cached)llama_free(cached);cached=nullptr;cachedTokens.clear();cachedScope.clear();cachedCapacity=0;cachedThreads=0;}
using Clock = std::chrono::steady_clock;
jlong ns(Clock::time_point start) {
    return std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-start).count();
}
void release() { clearCache(); if (model) llama_model_free(model); model=nullptr; loaded.clear(); }
void check() { if(stopped.load()) throw std::runtime_error("Cancelled"); }
std::string bytes(JNIEnv *e, jbyteArray a) {
    const auto n=e->GetArrayLength(a);
    std::string s(n,'\0');
    e->GetByteArrayRegion(a,0,n,reinterpret_cast<jbyte*>(s.data()));
    if(s.find('\0')!=std::string::npos) throw std::runtime_error("NUL in input");
    return s;
}
}
extern "C" JNIEXPORT void JNICALL Java_com_akgadvisory_athena_1mobile_NativeRuntime_reset(JNIEnv*,jobject) { stopped=false; }
extern "C" JNIEXPORT void JNICALL Java_com_akgadvisory_athena_1mobile_NativeRuntime_cancelNative(JNIEnv*,jobject) { stopped=true; }
extern "C" JNIEXPORT void JNICALL Java_com_akgadvisory_athena_1mobile_NativeRuntime_unload(JNIEnv*,jobject) {
    std::lock_guard<std::mutex> g(lock); release();
}
extern "C" JNIEXPORT void JNICALL Java_com_akgadvisory_athena_1mobile_NativeRuntime_clearNativeCache(JNIEnv*,jobject) {std::lock_guard<std::mutex> g(lock);clearCache();}
extern "C" JNIEXPORT jlongArray JNICALL Java_com_akgadvisory_athena_1mobile_NativeRuntime_generate(
    JNIEnv *e,jobject self,jstring path,jobjectArray roles,jobjectArray contents,jint limit,jint threads,jboolean keep,jstring scopeValue) {
    std::lock_guard<std::mutex> g(lock);
    try {
        check();
        auto total=Clock::now(), load=Clock::now();
        const char* scopeChars=e->GetStringUTFChars(scopeValue,nullptr);
        if(!scopeChars)throw std::runtime_error("Scope unavailable");
        std::string scope(scopeChars);e->ReleaseStringUTFChars(scopeValue,scopeChars);
        if(!keep||scope.empty()||scope!=cachedScope)clearCache();
        const char* p=e->GetStringUTFChars(path,nullptr);
        if(!p) return nullptr;
        std::string file(p); e->ReleaseStringUTFChars(path,p);
        if(!initialized){llama_backend_init();initialized=true;}
        if(!model || loaded!=file){
            release();
            auto mp=llama_model_default_params();mp.n_gpu_layers=0;mp.use_mmap=true;mp.use_mlock=false;
            mp.progress_callback=[](float,void*){return !stopped.load();};
#ifdef ATHENA_ACCELERATED
            if(llama_supports_gpu_offload())mp.n_gpu_layers=99;
#endif
            offloadLayers=mp.n_gpu_layers;
            model=llama_model_load_from_file(file.c_str(),mp);
            if(!model&&mp.n_gpu_layers>0&&!stopped.load()){
                mp.n_gpu_layers=0;offloadLayers=0;model=llama_model_load_from_file(file.c_str(),mp);
            }
            if(!model)throw std::runtime_error("Model load failed or cancelled");
            loaded=file;
        }
        const auto loadTime=ns(load);check();
        if(llama_model_has_encoder(model)||!llama_model_has_decoder(model))throw std::runtime_error("Text decoder model required");
        auto count=e->GetArrayLength(roles);
        if(count<1||count>128||count!=e->GetArrayLength(contents))throw std::runtime_error("Invalid chat");
        std::vector<std::string> rs,cs;rs.reserve(count);cs.reserve(count);
        for(int i=0;i<count;i++){
            auto r=(jbyteArray)e->GetObjectArrayElement(roles,i),c=(jbyteArray)e->GetObjectArrayElement(contents,i);
            rs.push_back(bytes(e,r));cs.push_back(bytes(e,c));e->DeleteLocalRef(r);e->DeleteLocalRef(c);
        }
        std::vector<llama_chat_message> chat;for(int i=0;i<count;i++)chat.push_back({rs[i].c_str(),cs[i].c_str()});
        auto tmpl=llama_model_chat_template(model,nullptr);
        if(!tmpl)throw std::runtime_error("No supported chat template; import an instruct GGUF");
        auto len=llama_chat_apply_template(tmpl,chat.data(),chat.size(),true,nullptr,0);
        if(len<=0||len>128000)throw std::runtime_error("Unsupported chat template");
        std::vector<char> prompt(len+1);
        auto written=llama_chat_apply_template(tmpl,chat.data(),chat.size(),true,prompt.data(),prompt.size());
        if(written!=len)throw std::runtime_error("Template failed");
        auto vocab=llama_model_get_vocab(model);
        auto n=-llama_tokenize(vocab,prompt.data(),len,nullptr,0,true,true);
        if(n<=0||n>4096)throw std::runtime_error("Prompt does not fit native context");
        std::vector<llama_token> tokens(n);
        if(llama_tokenize(vocab,prompt.data(),len,tokens.data(),n,true,true)!=n)throw std::runtime_error("Tokenizer failed");
        limit=std::clamp(limit,1,512);threads=std::clamp(threads,1,6);
        auto context=std::min(4096,((n+limit+255)/256)*256);
        if(n+limit>context||context>llama_model_n_ctx_train(model))throw std::runtime_error("Context capacity exceeded");
        auto cp=llama_context_default_params();cp.n_ctx=context;cp.n_batch=512;cp.n_ubatch=256;
        cp.n_threads=threads;cp.n_threads_batch=threads;cp.abort_callback=[](void*){return stopped.load();};
        int reused=0;
        if(cached&&cachedCapacity>=context&&cachedThreads==threads){
            auto memory=llama_get_memory(cached);
            if(memory&&llama_memory_seq_pos_min(memory,0)==0&&llama_memory_seq_pos_max(memory,0)==static_cast<int>(cachedTokens.size())-1)reused=athena_prefix(cachedTokens,tokens);
            if(reused==0||!llama_memory_seq_rm(memory,0,reused,-1)){clearCache();reused=0;}
        }else clearCache();
        if(!cached){
            cached=llama_init_from_model(model,cp);
            cachedCapacity=context;cachedThreads=threads;
        }
        auto *ctx=cached;
        if(!ctx)throw std::runtime_error("Context allocation failed");
        auto prefill=Clock::now();
        for(int i=reused;i<n;i+=512){check();if(llama_decode(ctx,llama_batch_get_one(tokens.data()+i,std::min(512,n-i)))!=0)throw std::runtime_error("Prompt evaluation failed");}
        auto prefillTime=ns(prefill); auto decode=Clock::now();
        std::unique_ptr<llama_sampler,decltype(&llama_sampler_free)> sampler(llama_sampler_chain_init(llama_sampler_chain_default_params()),llama_sampler_free);
        llama_sampler_chain_add(sampler.get(),llama_sampler_init_top_k(40));
        llama_sampler_chain_add(sampler.get(),llama_sampler_init_top_p(.9f,1));
        llama_sampler_chain_add(sampler.get(),llama_sampler_init_temp(.3f));
        llama_sampler_chain_add(sampler.get(),llama_sampler_init_dist(LLAMA_DEFAULT_SEED));
        auto cls=e->GetObjectClass(self);auto emit=e->GetMethodID(cls,"emit","([B)V");
        if(!emit)throw std::runtime_error("Streaming callback unavailable");
        int generated=0; jlong first=0;
        for(int i=0;i<limit;i++){
            check(); auto token=llama_sampler_sample(sampler.get(),ctx,-1);
            if(llama_vocab_is_eog(vocab,token))break;
            char buf[1024]; auto size=llama_token_to_piece(vocab,token,buf,sizeof(buf),0,false);
            if(size<0)throw std::runtime_error("Oversized token");
            if(size>0){
                if(!first)first=ns(total);
                auto chunk=e->NewByteArray(size);
                if(!chunk)throw std::runtime_error("Stream allocation failed");
                e->SetByteArrayRegion(chunk,0,size,reinterpret_cast<const jbyte*>(buf));
                e->CallVoidMethod(self,emit,chunk);e->DeleteLocalRef(chunk);
                if(e->ExceptionCheck())throw std::runtime_error("Stream failed");
            }
            generated++;
            if(i+1<limit){if(llama_decode(ctx,llama_batch_get_one(&token,1))!=0)throw std::runtime_error("Generation failed");tokens.push_back(token);}
        }
        check();
        jlong metrics[]={loadTime,prefillTime,ns(decode),n,generated,first,ns(total),reused,offloadLayers};
        if(keep&&!scope.empty()){cachedTokens=std::move(tokens);cachedScope=scope;}else clearCache();
        if(!keep)release();
        auto out=e->NewLongArray(9);if(out)e->SetLongArrayRegion(out,0,9,metrics);return out;
    } catch(const std::exception& ex) {
        release();
        if(!e->ExceptionCheck())e->ThrowNew(e->FindClass("java/lang/IllegalStateException"),ex.what());
        return nullptr;
    }
}
