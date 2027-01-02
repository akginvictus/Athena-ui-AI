#include "../native/cpp/prefix_cache.h"
#include <cassert>
int main(){
    using V=std::vector<int>;
    assert(athena_prefix(V{1,2,3},V{1,2,3,4})==3);
    assert(athena_prefix(V{1,2,3},V{1,2,3})==2);
    assert(athena_prefix(V{1,2,3},V{1,4,3})==1);
    assert(athena_prefix(V{1,2,3},V{4,2,3})==0);
    assert(athena_prefix(V{1,2,3},V{})==0);
    assert(athena_prefix(V{},V{1,2,3})==0);
}
