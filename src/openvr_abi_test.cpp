#include "openvr_abi.h"
#include <cstdio>
// /Zp4 and /Zp8 callers must both get OpenVR's 8-byte structures while their
// own layout remains unchanged after including the boundary header.
struct CallerLayout {char byte;double value;};
#ifdef EXPECT_PACK4
static_assert(offsetof(CallerLayout,value)==4,"Caller packing was not restored");
#else
static_assert(offsetof(CallerLayout,value)==8,"Caller packing was not restored");
#endif
int main(){std::puts("Passed: OpenVR input sizes/offsets and restored caller packing.");}
