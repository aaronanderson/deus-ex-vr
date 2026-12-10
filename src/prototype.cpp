#include <windows.h>
#include <d3d11.h>
#include <d3dcompiler.h>
#include <dxgi.h>
#include <wrl/client.h>
#include <openvr.h>
#include <chrono>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>
#include <algorithm>
#include <cstdlib>
#include <limits>
#include "tracking_math.h"
using Microsoft::WRL::ComPtr;
using seated::Vec3;

static void check(HRESULT hr, const char* what) {
    if (FAILED(hr)) throw std::runtime_error(std::string(what)+" HRESULT="+std::to_string(static_cast<unsigned long>(hr)));
}
static bool recenterRequested=false;
static LRESULT CALLBACK windowProc(HWND h, UINT msg, WPARAM w, LPARAM l) {
    if (msg==WM_CLOSE) { DestroyWindow(h); return 0; }
    if (msg==WM_DESTROY) { PostQuitMessage(0); return 0; }
    if (msg==WM_KEYDOWN && w==VK_ESCAPE) { DestroyWindow(h); return 0; }
    if (msg==WM_KEYDOWN && w=='R') recenterRequested=true;
    return DefWindowProcW(h,msg,w,l);
}
static Vec3 column(const vr::HmdMatrix34_t& m,int i) { return {m.m[0][i],m.m[1][i],m.m[2][i]}; }
static Vec3 rotate(const vr::HmdMatrix34_t& m,Vec3 v) {
    return {m.m[0][0]*v.x+m.m[0][1]*v.y+m.m[0][2]*v.z,
            m.m[1][0]*v.x+m.m[1][1]*v.y+m.m[1][2]*v.z,
            m.m[2][0]*v.x+m.m[2][1]*v.y+m.m[2][2]*v.z};
}
struct Float4 { float x,y,z,w; };
static Float4 f4(Vec3 v) { return {v.x,v.y,v.z,0}; }
struct EyeConstants { Float4 right,up,back,origin,tangents; };
static_assert(sizeof(EyeConstants)%16==0);

// Analytic room geometry makes this test independent of game assets and shaders.
static const char* shader=R"HLSL(
cbuffer Eye : register(b0) { float4 Right,Up,Back,Origin,Tangents; };
Texture2D Mirror : register(t0);
SamplerState Sample : register(s0);
struct V { float4 p:SV_Position; float2 uv:TEXCOORD; };
V vs(uint id:SV_VertexID) {
    V v; v.uv=float2((id<<1)&2,id&2);
    v.p=float4(v.uv*float2(2,-2)+float2(-1,1),0,1); return v;
}
float box(float3 o,float3 d,float3 lo,float3 hi) {
    float3 safe=sign(d)*max(abs(d),0.000001);
    safe+=float3(d.x==0?0.000001:0,d.y==0?0.000001:0,d.z==0?0.000001:0);
    float3 a=(lo-o)/safe,b=(hi-o)/safe;
    float3 n=min(a,b), f=max(a,b);
    float nearT=max(n.x,max(n.y,n.z)),farT=min(f.x,min(f.y,f.z));
    return farT>=max(nearT,0) ? (nearT>0?nearT:farT) : 1e6;
}
float4 ps(V v):SV_Target {
    float x=lerp(Tangents.x,Tangents.y,v.uv.x);
    float y=-lerp(Tangents.z,Tangents.w,v.uv.y);
    float3 d=normalize(Right.xyz*x+Up.xyz*y-Back.xyz),o=Origin.xyz;
    float t=box(o,d,float3(-4,0,-5),float3(4,3.2,4));
    float3 p=o+d*t;
    float3 color=float3(0.09,0.13,0.18);
    if(t<1e5) {
        float2 grid=abs(frac(p.xz*2+0.5)-0.5);
        if(p.y<0.005) color=min(grid.x,grid.y)<0.025?float3(0.23,0.42,0.42):float3(0.07,0.10,0.12);
        else if(p.y>3.195) color=float3(0.07,0.09,0.12);
        else {
            float stripe=abs(frac(p.y*2+0.5)-0.5);
            color=stripe<0.025?float3(0.24,0.31,0.36):float3(0.10,0.14,0.19);
            if(p.z< -4.99 && abs(p.x)<0.7 && p.y>1.2 && p.y<2.2) color=float3(0.08,0.55,0.38);
        }
    }
    float a=box(o,d,float3(-1.4,0,-2.8),float3(-0.8,0.8,-2.2));
    float b=box(o,d,float3(0.8,0,-3.8),float3(1.4,1.2,-3.2));
    if(a<t) { t=a; color=float3(0.65,0.25,0.08); }
    if(b<t) { t=b; color=float3(0.08,0.30,0.65); }
    return float4(pow(saturate(color/(1+0.035*t*t)),1.0/2.2),1);
}
float4 mirrorPS(V v):SV_Target { return Mirror.Sample(Sample,v.uv); }
)HLSL";

struct VrLifetime { bool initialized=false; ~VrLifetime(){if(initialized) vr::VR_Shutdown();} };

int main(int argc,char** argv) {
    bool probe=false;
    int duration=0;
    for(int i=1;i<argc;++i) {
        std::string arg=argv[i];
        if(arg=="--probe") probe=true;
        else if(arg=="--seconds" && i+1<argc) {
            char* end=nullptr; long value=std::strtol(argv[++i],&end,10);
            if(*end || value<=0 || value>86400) { std::cerr<<"Seconds must be between 1 and 86400.\n"; return 2; }
            duration=static_cast<int>(value);
        }
        else { std::cerr<<"Usage: DeusExVR.exe [--probe] [--seconds N]\n"; return 2; }
    }
    std::ofstream log("prototype.log",std::ios::app);
    auto report=[&](const std::string& s){ std::cout<<s<<std::endl; log<<s<<std::endl; };
    VrLifetime runtime;
    try {
        report("Starting seated VR prototype (standalone test room; no game integration yet).");
        vr::EVRInitError err=vr::VRInitError_None;
        auto system=vr::VR_Init(&err,probe?vr::VRApplication_Background:vr::VRApplication_Scene);
        if(err!=vr::VRInitError_None) throw std::runtime_error(vr::VR_GetVRInitErrorAsEnglishDescription(err));
        runtime.initialized=true;
        char model[256]{};
        system->GetStringTrackedDeviceProperty(vr::k_unTrackedDeviceIndex_Hmd,vr::Prop_ModelNumber_String,model,sizeof(model));
        report(std::string("Runtime-reported headset model: ")+model);
        int32_t adapterIndex=-1;
        system->GetDXGIOutputInfo(&adapterIndex);
        if(adapterIndex<0) throw std::runtime_error("SteamVR did not provide a graphics adapter.");
        ComPtr<IDXGIFactory1> factory;
        check(CreateDXGIFactory1(IID_PPV_ARGS(&factory)),"CreateDXGIFactory1");
        ComPtr<IDXGIAdapter1> adapter;
        check(factory->EnumAdapters1(static_cast<UINT>(adapterIndex),&adapter),"SteamVR adapter");
        DXGI_ADAPTER_DESC1 desc{}; adapter->GetDesc1(&desc);
        char gpu[256]{}; WideCharToMultiByte(CP_UTF8,0,desc.Description,-1,gpu,sizeof(gpu),nullptr,nullptr);
        report(std::string("SteamVR adapter: ")+gpu+" index="+std::to_string(adapterIndex));
        uint32_t width=0,height=0; system->GetRecommendedRenderTargetSize(&width,&height);
        report("Recommended per-eye size: "+std::to_string(width)+"x"+std::to_string(height));
        if(probe) {
            vr::TrackedDevicePose_t poses[vr::k_unMaxTrackedDeviceCount]{};
            system->GetDeviceToAbsoluteTrackingPose(vr::TrackingUniverseStanding,0,poses,vr::k_unMaxTrackedDeviceCount);
            const auto& p=poses[0];
            report("Connected="+std::to_string(p.bDeviceIsConnected)+" validPose="+std::to_string(p.bPoseIsValid));
            float projectionError=0;
            for(int e=0;e<2;++e){
                const auto eye=static_cast<vr::EVREye>(e);float tangents[4]{};
                system->GetProjectionRaw(eye,&tangents[0],&tangents[1],&tangents[2],&tangents[3]);
                const auto projection=system->GetProjectionMatrix(eye,.5f,100000.f);
                const auto transform=system->GetEyeToHeadTransform(eye);
                report("Eye "+std::to_string(e)+" offset metres="+std::to_string(transform.m[0][3])+","+std::to_string(transform.m[1][3])+","+std::to_string(transform.m[2][3]));
                for(float depth:{1.f,100.f,10000.f})for(float x:{-.25f,0.f,.25f})for(float y:{-.25f,0.f,.25f}){
                    const float point[]={x*depth,-y*depth,-depth,1.f};float clip[4]{};
                    for(int row=0;row<4;++row)for(int c=0;c<4;++c)clip[row]+=projection.m[row][c]*point[c];
                    const auto ours=seated::projectUnrealView({x*depth,y*depth,depth},tangents);
                    projectionError=std::max(projectionError,std::abs(clip[0]/clip[3]-ours.x/ours.w));
                    projectionError=std::max(projectionError,std::abs(clip[1]/clip[3]-ours.y/ours.w));
                }
            }
            report("Projection NDC max error versus runtime="+std::to_string(projectionError));
            for(uint32_t i=1;i<vr::k_unMaxTrackedDeviceCount;++i)if(system->IsTrackedDeviceConnected(i)&&system->GetTrackedDeviceClass(i)==vr::TrackedDeviceClass_Controller){
                char type[256]{};system->GetStringTrackedDeviceProperty(i,vr::Prop_ControllerType_String,type,sizeof(type));
                report("Controller index="+std::to_string(i)+" type="+type+" role="+std::to_string(system->GetControllerRoleForTrackedDeviceIndex(i)));
            }
            if(projectionError>.0001f)throw std::runtime_error("Native eye projection differs from runtime");
            return p.bDeviceIsConnected && p.bPoseIsValid?0:3;
        }
        auto compositor=vr::VRCompositor();
        if(!compositor) throw std::runtime_error("VR compositor unavailable.");
        compositor->SetTrackingSpace(vr::TrackingUniverseStanding);
        WNDCLASSW wc{}; wc.lpfnWndProc=windowProc; wc.hInstance=GetModuleHandleW(nullptr); wc.lpszClassName=L"DeusExVRPrototype";
        if(!RegisterClassW(&wc)) throw std::runtime_error("Cannot register preview window.");
        HWND window=CreateWindowW(wc.lpszClassName,L"Deus Ex VR foundation | R: recenter | Esc: exit",WS_OVERLAPPEDWINDOW,
            CW_USEDEFAULT,CW_USEDEFAULT,1000,700,nullptr,nullptr,wc.hInstance,nullptr);
        if(!window) throw std::runtime_error("Cannot create preview window.");
        ShowWindow(window,SW_SHOW);
        DXGI_SWAP_CHAIN_DESC sd{}; sd.BufferDesc.Width=960; sd.BufferDesc.Height=640;
        sd.BufferDesc.Format=DXGI_FORMAT_R8G8B8A8_UNORM; sd.SampleDesc.Count=1;
        sd.BufferUsage=DXGI_USAGE_RENDER_TARGET_OUTPUT; sd.BufferCount=2; sd.OutputWindow=window;
        sd.Windowed=TRUE; sd.SwapEffect=DXGI_SWAP_EFFECT_DISCARD;
        ComPtr<ID3D11Device> device; ComPtr<ID3D11DeviceContext> context; ComPtr<IDXGISwapChain> swap;
        D3D_FEATURE_LEVEL level;
        const D3D_FEATURE_LEVEL levels[]={D3D_FEATURE_LEVEL_11_0};
        check(D3D11CreateDeviceAndSwapChain(adapter.Get(),D3D_DRIVER_TYPE_UNKNOWN,nullptr,0,levels,1,D3D11_SDK_VERSION,
            &sd,&swap,&device,&level,&context),"D3D11 on SteamVR adapter");
        ComPtr<ID3D11Texture2D> backbuffer; ComPtr<ID3D11RenderTargetView> preview;
        check(swap->GetBuffer(0,IID_PPV_ARGS(&backbuffer)),"Preview buffer");
        check(device->CreateRenderTargetView(backbuffer.Get(),nullptr,&preview),"Preview target");
        // Modest resolution while validating tracking. Preserve recommended aspect ratio.
        const float scale=std::min(1.0f,1600.0f/static_cast<float>(std::max(width,height)));
        width=std::max(1u,static_cast<UINT>(width*scale)); height=std::max(1u,static_cast<UINT>(height*scale));
        report("Prototype per-eye size: "+std::to_string(width)+"x"+std::to_string(height));
        ComPtr<ID3D11Texture2D> eyeTexture[2]; ComPtr<ID3D11RenderTargetView> eyeTarget[2]; ComPtr<ID3D11ShaderResourceView> eyeSRV[2];
        D3D11_TEXTURE2D_DESC td{}; td.Width=width; td.Height=height; td.MipLevels=1; td.ArraySize=1;
        td.Format=DXGI_FORMAT_R8G8B8A8_UNORM; td.SampleDesc.Count=1; td.BindFlags=D3D11_BIND_RENDER_TARGET|D3D11_BIND_SHADER_RESOURCE;
        for(int i=0;i<2;++i) {
            check(device->CreateTexture2D(&td,nullptr,&eyeTexture[i]),"Eye texture");
            check(device->CreateRenderTargetView(eyeTexture[i].Get(),nullptr,&eyeTarget[i]),"Eye target");
            check(device->CreateShaderResourceView(eyeTexture[i].Get(),nullptr,&eyeSRV[i]),"Eye preview");
        }
        auto compile=[&](const char* entry,const char* target){
            ComPtr<ID3DBlob> code,errors;
            HRESULT hr=D3DCompile(shader,strlen(shader),"room",nullptr,nullptr,entry,target,D3DCOMPILE_ENABLE_STRICTNESS,0,&code,&errors);
            if(FAILED(hr) && errors) report(static_cast<const char*>(errors->GetBufferPointer()));
            check(hr,entry); return code;
        };
        auto vsCode=compile("vs","vs_5_0"),psCode=compile("ps","ps_5_0"),mirrorCode=compile("mirrorPS","ps_5_0");
        ComPtr<ID3D11VertexShader> vs; ComPtr<ID3D11PixelShader> ps,mirrorPS;
        check(device->CreateVertexShader(vsCode->GetBufferPointer(),vsCode->GetBufferSize(),nullptr,&vs),"Vertex shader");
        check(device->CreatePixelShader(psCode->GetBufferPointer(),psCode->GetBufferSize(),nullptr,&ps),"Room shader");
        check(device->CreatePixelShader(mirrorCode->GetBufferPointer(),mirrorCode->GetBufferSize(),nullptr,&mirrorPS),"Mirror shader");
        D3D11_BUFFER_DESC bd{}; bd.ByteWidth=sizeof(EyeConstants); bd.Usage=D3D11_USAGE_DEFAULT; bd.BindFlags=D3D11_BIND_CONSTANT_BUFFER;
        ComPtr<ID3D11Buffer> constants; check(device->CreateBuffer(&bd,nullptr,&constants),"Eye constants");
        D3D11_SAMPLER_DESC samp{}; samp.Filter=D3D11_FILTER_MIN_MAG_MIP_LINEAR;
        samp.AddressU=samp.AddressV=samp.AddressW=D3D11_TEXTURE_ADDRESS_CLAMP;
        ComPtr<ID3D11SamplerState> sampler; check(device->CreateSamplerState(&samp,&sampler),"Mirror sampler");
        D3D11_RASTERIZER_DESC rd{}; rd.FillMode=D3D11_FILL_SOLID; rd.CullMode=D3D11_CULL_NONE; rd.DepthClipEnable=TRUE;
        ComPtr<ID3D11RasterizerState> raster; check(device->CreateRasterizerState(&rd,&raster),"Rasterizer");
        context->RSSetState(raster.Get()); context->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
        context->VSSetShader(vs.Get(),nullptr,0); ID3D11Buffer* cb=constants.Get(); context->PSSetConstantBuffers(0,1,&cb);
        seated::Anchor anchor;
        bool running=true,wasValid=false; uint64_t frames=0,validFrames=0,submittedFrames=0; int lastSubmitError=0;
        auto start=std::chrono::steady_clock::now();
        report("R recenters when preview has focus. Escape closes preview. Close window to stop.");
        while(running) {
            MSG msg; while(PeekMessageW(&msg,nullptr,0,0,PM_REMOVE)) {
                if(msg.message==WM_QUIT) running=false;
                TranslateMessage(&msg); DispatchMessageW(&msg);
            }
            if(!running) break;
            vr::VREvent_t event{}; while(system->PollNextEvent(&event,sizeof(event))) {
                if(event.eventType==vr::VREvent_Quit) { system->AcknowledgeQuit_Exiting(); running=false; }
            }
            if(!running) break;
            if(duration>0 && std::chrono::duration<double>(std::chrono::steady_clock::now()-start).count()>=duration) break;
            vr::TrackedDevicePose_t poses[vr::k_unMaxTrackedDeviceCount]{};
            auto wait=compositor->WaitGetPoses(poses,vr::k_unMaxTrackedDeviceCount,nullptr,0);
            if(wait!=vr::VRCompositorError_None) throw std::runtime_error("WaitGetPoses failed: "+std::to_string(wait));
            const auto& hmd=poses[0];
            const bool valid=hmd.bPoseIsValid && hmd.bDeviceIsConnected && hmd.eTrackingResult==vr::TrackingResult_Running_OK;
            if(valid!=wasValid) { report(valid?"Tracking valid":"Tracking unavailable; scene blacked out"); wasValid=valid; }
            const auto& pose=hmd.mDeviceToAbsoluteTracking;
            if(valid && (!anchor.ready || recenterRequested)) {
                anchor.recenter(column(pose,3),column(pose,2)); recenterRequested=false; report("Seated origin and yaw recentered.");
            }
            ID3D11ShaderResourceView* none=nullptr; context->PSSetShaderResources(0,1,&none);
            context->PSSetShader(ps.Get(),nullptr,0);
            D3D11_VIEWPORT vp{0,0,static_cast<float>(width),static_cast<float>(height),0,1}; context->RSSetViewports(1,&vp);
            for(int eye=0;eye<2;++eye) {
                ID3D11RenderTargetView* target=eyeTarget[eye].Get(); context->OMSetRenderTargets(1,&target,nullptr);
                const float black[]={0,0,0,1}; context->ClearRenderTargetView(target,black);
                if(valid) {
                    const auto e=static_cast<vr::EVREye>(eye); auto eyePose=system->GetEyeToHeadTransform(e);
                    EyeConstants c{};
                    c.right=f4(anchor.direction(rotate(pose,column(eyePose,0))));
                    c.up=f4(anchor.direction(rotate(pose,column(eyePose,1))));
                    c.back=f4(anchor.direction(rotate(pose,column(eyePose,2))));
                    c.origin=f4(anchor.point(column(pose,3)+rotate(pose,column(eyePose,3))));
                    system->GetProjectionRaw(e,&c.tangents.x,&c.tangents.y,&c.tangents.z,&c.tangents.w);
                    context->UpdateSubresource(constants.Get(),0,nullptr,&c,0,0); context->Draw(3,0);
                }
            }
            context->OMSetRenderTargets(0,nullptr,nullptr);
            int submitError=0;
            for(int eye=0;eye<2;++eye) {
                vr::Texture_t texture{eyeTexture[eye].Get(),vr::TextureType_DirectX,vr::ColorSpace_Gamma};
                auto result=compositor->Submit(static_cast<vr::EVREye>(eye),&texture);
                if(result!=vr::VRCompositorError_None) submitError=result;
            }
            if(submitError!=lastSubmitError) { report("Compositor submission status="+std::to_string(submitError)); lastSubmitError=submitError; }
            if(submitError!=0 && submitError!=vr::VRCompositorError_DoNotHaveFocus) throw std::runtime_error("Eye submission failed: "+std::to_string(submitError));
            if(submitError==0) ++submittedFrames;
            ID3D11RenderTargetView* mirrorTarget=preview.Get(); context->OMSetRenderTargets(1,&mirrorTarget,nullptr);
            D3D11_VIEWPORT mv{0,0,960,640,0,1}; context->RSSetViewports(1,&mv);
            context->PSSetShader(mirrorPS.Get(),nullptr,0);
            ID3D11ShaderResourceView* srv=eyeSRV[0].Get(); context->PSSetShaderResources(0,1,&srv);
            ID3D11SamplerState* ss=sampler.Get(); context->PSSetSamplers(0,1,&ss); context->Draw(3,0);
            check(swap->Present(0,0),"Preview present"); context->Flush();
            ++frames; if(valid) ++validFrames;
        }
        compositor->ClearLastSubmittedFrame();
        report("Finished. frames="+std::to_string(frames)+" validTrackingFrames="+std::to_string(validFrames)+" submittedStereoFrames="+std::to_string(submittedFrames));
        return frames>0 && validFrames>0 && submittedFrames>0?0:4;
    } catch(const std::exception& e) { report(std::string("ERROR: ")+e.what()); return 1; }
}
