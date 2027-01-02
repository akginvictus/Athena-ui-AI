#pragma once
#include <vector>
#include <algorithm>
// Always re-evaluate at least the last prompt token to recover fresh logits.
template<class T> int athena_prefix(const std::vector<T>& old,const std::vector<T>& next){
    if(next.empty())return 0;
    const auto limit=std::min(old.size(),next.size()-1);
    std::size_t i=0;
    while(i<limit&&old[i]==next[i])++i;
    return static_cast<int>(i);
}
