#pragma once
#include <cstddef>
// The UE1 bridge is built with /Zp4. Several OpenVR interfaces declare input
// structures outside the header's own packing regions and require MSVC's
// default 8-byte ABI. Keep that boundary explicit without changing UE1 layout.
#pragma pack(push,8)
#include <openvr.h>
#pragma pack(pop)
static_assert(sizeof(vr::InputAnalogActionData_t)==48,"OpenVR analog input ABI");
static_assert(offsetof(vr::InputAnalogActionData_t,activeOrigin)==8,"OpenVR origin offset");
static_assert(offsetof(vr::InputAnalogActionData_t,x)==16,"OpenVR stick axis offset");
static_assert(sizeof(vr::InputOriginInfo_t)==144,"OpenVR origin info ABI");
static_assert(sizeof(vr::InputDigitalActionData_t)==24,"OpenVR digital input ABI");
static_assert(sizeof(vr::VRActiveActionSet_t)==32,"OpenVR active action set ABI");
