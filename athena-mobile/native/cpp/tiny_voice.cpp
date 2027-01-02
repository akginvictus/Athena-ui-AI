#include <jni.h>
#include <string>
#include <atomic>
#include <vector>
#include <algorithm>
#ifdef ATHENA_TINYASR
#include <tinyasr.h>
#include <memory>
#endif
static std::atomic<bool> cancelled{false};
extern "C" JNIEXPORT jboolean JNICALL Java_com_akgadvisory_athena_1mobile_TinyVoice_availableNative(JNIEnv*,jobject){
#ifdef ATHENA_TINYASR
    return tinyasr_version()==10;
#else
    return false;
#endif
}
extern "C" JNIEXPORT void JNICALL Java_com_akgadvisory_athena_1mobile_TinyVoice_resetNative(JNIEnv*,jobject){cancelled=false;}
extern "C" JNIEXPORT void JNICALL Java_com_akgadvisory_athena_1mobile_TinyVoice_cancelNative(JNIEnv*,jobject){cancelled=true;}
extern "C" JNIEXPORT jbyteArray JNICALL Java_com_akgadvisory_athena_1mobile_TinyVoice_transcribe(JNIEnv* e,jobject,jstring model,jstring vad,jstring lang,jshortArray audio){
#ifdef ATHENA_TINYASR
    auto string=[&](jstring v){const char*p=e->GetStringUTFChars(v,nullptr);if(!p)return std::string();std::string s(p);e->ReleaseStringUTFChars(v,p);return s;};
    auto mpath=string(model),vpath=string(vad),language=string(lang);
    char err[512]{};
    using Models=std::unique_ptr<tinyasr_models,decltype(&tinyasr_free)>;
    using Session=std::unique_ptr<tinyasr_file,decltype(&tinyasr_file_free)>;
    if(cancelled)return nullptr;
    Models m(tinyasr_load_file(mpath.c_str(),vpath.c_str(),err,sizeof err),tinyasr_free);
    if(!m||cancelled)return nullptr;
    tinyasr_set_threads(m.get(),2);
    Session s(tinyasr_file_new(m.get(),language.c_str(),0,err,sizeof err),tinyasr_file_free);
    if(!s)return nullptr;
    auto size=e->GetArrayLength(audio);if(size<1||size>480000)return nullptr;
    std::string output;
    auto drain=[&](){while(!cancelled){const char*p=tinyasr_file_next(s.get());if(!p)break;output+=p;output+='\n';if(output.size()>65536)return false;}return !cancelled;};
    std::vector<jshort> samples(16000);std::vector<float> pcm(16000);
    for(int i=0;i<size&&!cancelled;i+=16000){
        int n=std::min(16000,size-i);e->GetShortArrayRegion(audio,i,n,samples.data());
        if(e->ExceptionCheck())return nullptr;
        for(int j=0;j<n;j++)pcm[j]=samples[j]/32768.f;
        tinyasr_file_push(s.get(),pcm.data(),n);if(!drain())return nullptr;
    }
    if(cancelled)return nullptr;
    tinyasr_file_finish(s.get());if(!drain())return nullptr;
    auto bytes=e->NewByteArray(output.size());if(bytes)e->SetByteArrayRegion(bytes,0,output.size(),reinterpret_cast<const jbyte*>(output.data()));return bytes;
#else
    return nullptr;
#endif
}
