#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include "openvr_abi.h"
#include "view_math.h"
#include "game/gpu.h"
#include <filesystem>
#include <iostream>
#include <string>
#include <vector>
#include <chrono>
#include <stdexcept>

static bool running=true;static int command=0;
static LRESULT CALLBACK windowProc(HWND h,UINT m,WPARAM w,LPARAM l){
    if(m==WM_CLOSE){running=false;return 0;}
    if(m==WM_KEYDOWN){if(l&(1LL<<30))return 0;if(w==VK_ESCAPE)running=false;else command=static_cast<int>(w);return 0;}
    return DefWindowProcW(h,m,w,l);
}
static seated::Vec3 column(const vr::HmdMatrix34_t& m,int i){return {m.m[0][i],m.m[1][i],m.m[2][i]};}
static seated::Orientation basis(const vr::HmdMatrix34_t& m){return {column(m,0),column(m,1),column(m,2)};}
static GameTexture* chart(GameGPU* gpu,bool face=true,float distance=2.f,float brightness=.8f,int resolution=2400,bool point=true){
    constexpr int width=2048,height=1536;
    BITMAPINFO info{};info.bmiHeader.biSize=sizeof(BITMAPINFOHEADER);info.bmiHeader.biWidth=width;info.bmiHeader.biHeight=-height;
    info.bmiHeader.biPlanes=1;info.bmiHeader.biBitCount=32;info.bmiHeader.biCompression=BI_RGB;
    void* pixels=nullptr;HDC dc=CreateCompatibleDC(nullptr);HBITMAP bitmap=CreateDIBSection(dc,&info,DIB_RGB_COLORS,&pixels,nullptr,0);
    if(!dc||!bitmap){if(bitmap)DeleteObject(bitmap);if(dc)DeleteDC(dc);throw std::runtime_error("Calibration chart allocation failed");}
    auto previous=SelectObject(dc,bitmap);RECT all{0,0,width,height};HBRUSH background=CreateSolidBrush(RGB(26,29,33));FillRect(dc,&all,background);DeleteObject(background);
    SetBkMode(dc,TRANSPARENT);SetTextColor(dc,RGB(222,222,216));
    auto text=[&](int x,int y,int size,const wchar_t* value){
        HFONT font=CreateFontW(-size,0,0,0,FW_NORMAL,FALSE,FALSE,FALSE,DEFAULT_CHARSET,OUT_DEFAULT_PRECIS,CLIP_DEFAULT_PRECIS,ANTIALIASED_QUALITY,DEFAULT_PITCH,L"Segoe UI");
        auto old=SelectObject(dc,font);TextOutW(dc,x,y,value,static_cast<int>(wcslen(value)));SelectObject(dc,old);DeleteObject(font);
    };
    text(120,70,76,L"SEATED VR CALIBRATION");
    text(120,175,40,L"Stationary scene. No walking, aiming or game interactions.");
    text(120,280,60,L"Large text: doors, inventory, objectives");
    text(120,385,48,L"Medium text: Read comfortably without leaning forward.");
    text(120,475,38,L"Smaller text: Compare clarity while your head is still.");
    text(120,555,30,L"Reference only: This uses grayscale system fonts, not the game's bitmap font atlas.");
    HPEN pen=CreatePen(PS_SOLID,3,RGB(174,179,180));auto oldPen=SelectObject(dc,pen);auto oldBrush=SelectObject(dc,GetStockObject(HOLLOW_BRUSH));
    Rectangle(dc,110,685,1938,1110);
    MoveToEx(dc,1024,760,nullptr);LineTo(dc,1024,1035);MoveToEx(dc,885,895,nullptr);LineTo(dc,1163,895);
    Ellipse(dc,955,826,1093,964);
    for(int x=180;x<580;x+=28){MoveToEx(dc,x,770,nullptr);LineTo(dc,x,1010);}
    for(int y=770;y<1020;y+=28){MoveToEx(dc,1450,y,nullptr);LineTo(dc,1840,y);}
    SelectObject(dc,oldBrush);SelectObject(dc,oldPen);DeleteObject(pen);
    text(120,1160,42,L"The centre circle should combine into one stable image.");
    text(120,1245,34,L"H: face/world anchor   D: 1.5 / 2 / 2.5 / 3 metres   F2/F3: resolution");
    text(120,1315,34,L"B: brightness   F11: point/linear filtering   Home: recenter   Esc: exit");
    wchar_t status[180];swprintf_s(status,L"Current: %s | %.1f metres | %d pixels/eye | UI %d%% | %s",face?L"face-relative":L"world-fixed",distance,resolution,static_cast<int>(std::lround(brightness*100)),point?L"point":L"linear");text(120,1365,26,status);
    text(120,1400,30,L"Stop if uncomfortable. This chart is not a vision test or a diagnosis.");
    GdiFlush();std::vector<unsigned char> rgba(static_cast<size_t>(width)*height*4);auto source=static_cast<unsigned char*>(pixels);
    for(size_t i=0;i<static_cast<size_t>(width)*height;++i){rgba[i*4]=source[i*4+2];rgba[i*4+1]=source[i*4+1];rgba[i*4+2]=source[i*4];rgba[i*4+3]=255;}
    SelectObject(dc,previous);DeleteObject(bitmap);DeleteDC(dc);return gameGPUTexture(gpu,width,height,rgba.data());
}
int main(int argc,char** argv){
    bool desktop=false,selfTest=false,hidden=false;int seconds=0,resolution=2400;std::string captures;
    for(int i=1;i<argc;++i){std::string a=argv[i];
        if(a=="--desktop")desktop=true;else if(a=="--self-test"){selfTest=true;desktop=true;hidden=true;}
        else if(a=="--hidden")hidden=true;else if(a=="--seconds"&&i+1<argc)seconds=std::stoi(argv[++i]);
        else if(a=="--resolution"&&i+1<argc)resolution=std::stoi(argv[++i]);else if(a=="--capture"&&i+1<argc)captures=argv[++i];
        else {std::cerr<<"Usage: VRCalibration [--desktop] [--self-test] [--hidden] [--seconds N] [--resolution N] [--capture DIR]\n";return 2;}}
    if(seconds<0||seconds>600||resolution<960||resolution>3200){std::cerr<<"Invalid duration or resolution\n";return 2;}
    GameGPU* gpu=nullptr;GameTexture* texture=nullptr;bool vrReady=false;HWND window=nullptr;
    try{
        vr::IVRSystem* system=nullptr;int32_t adapter=-1;vr::HmdMatrix34_t eyes[2]{};float tangents[2][4]{};
        if(!desktop){vr::EVRInitError error;system=vr::VR_Init(&error,vr::VRApplication_Scene);if(error)throw std::runtime_error(vr::VR_GetVRInitErrorAsEnglishDescription(error));vrReady=true;
            system->GetDXGIOutputInfo(&adapter);vr::VRCompositor()->SetTrackingSpace(vr::TrackingUniverseStanding);
            for(int e=0;e<2;++e){eyes[e]=system->GetEyeToHeadTransform(static_cast<vr::EVREye>(e));system->GetProjectionRaw(static_cast<vr::EVREye>(e),&tangents[e][0],&tangents[e][1],&tangents[e][2],&tangents[e][3]);}}
        else for(int e=0;e<2;++e){eyes[e].m[0][0]=eyes[e].m[1][1]=eyes[e].m[2][2]=1;eyes[e].m[0][3]=e==0?-.0335f:.0335f;tangents[e][0]=tangents[e][2]=-1;tangents[e][1]=tangents[e][3]=1;}
        WNDCLASSW wc{};wc.lpfnWndProc=windowProc;wc.hInstance=GetModuleHandleW(nullptr);wc.lpszClassName=L"DeusExVRCalibration";RegisterClassW(&wc);
        window=CreateWindowW(wc.lpszClassName,L"Deus Ex VR comfort calibration",WS_OVERLAPPEDWINDOW,CW_USEDEFAULT,CW_USEDEFAULT,1000,800,nullptr,nullptr,wc.hInstance,nullptr);
        if(!window)throw std::runtime_error("Calibration window failed");if(!hidden)ShowWindow(window,SW_SHOW);
        gpu=gameGPUCreate(window,adapter,960,960);gameGPUResizeEyes(gpu,resolution,resolution);texture=chart(gpu,true,2.f,.8f,resolution,true);
        std::cout<<(desktop?"DESKTOP: no headset initialization or submission":"VR: stationary calibration scene")<<"\nAdapter: "<<gameGPUAdapterName(gpu)<<"\n";
        if(!captures.empty())std::filesystem::create_directories(captures);
        seated::Anchor anchor;bool face=true,point=true;float distance=2.f,brightness=.8f;uint64_t frames=0,submitted=0;int captured=0;
        const auto started=std::chrono::steady_clock::now();
        while(running){MSG msg;while(PeekMessageW(&msg,nullptr,0,0,PM_REMOVE)){TranslateMessage(&msg);DispatchMessageW(&msg);}if(!running)break;
            vr::HmdMatrix34_t head{};bool valid=true;
            if(system){vr::TrackedDevicePose_t poses[vr::k_unMaxTrackedDeviceCount]{};vr::VRCompositor()->WaitGetPoses(poses,vr::k_unMaxTrackedDeviceCount,nullptr,0);head=poses[0].mDeviceToAbsoluteTracking;valid=poses[0].bPoseIsValid&&poses[0].bDeviceIsConnected;
                vr::VREvent_t event{};while(system->PollNextEvent(&event,sizeof(event)))if(event.eventType==vr::VREvent_Quit){system->AcknowledgeQuit_Exiting();running=false;}}
            else {auto b=seated::headOrientation(selfTest&&frames>=60?20.f:0.f,0,0);const seated::Vec3 cols[]={b.right,b.up,b.back,{0,0,0}};for(int c=0;c<4;++c){head.m[0][c]=cols[c].x;head.m[1][c]=cols[c].y;head.m[2][c]=cols[c].z;}}
            const bool previousFace=face,previousPoint=point;const float previousDistance=distance,previousBrightness=brightness;const int previousResolution=resolution;
            if(command==VK_HOME||(!anchor.ready&&valid))anchor.recenter(column(head,3),column(head,2));
            if(command=='H')face=!face;if(command=='D')distance=distance>=2.9f?1.5f:distance+.5f;if(command=='B')brightness=brightness<.55f?1.f:brightness-.1f;
            if(command==VK_F11)point=!point;if(command==VK_F2||command==VK_F3){auto p=seated::stepResolution(resolution,command==VK_F3);gameGPUResizeEyes(gpu,p.width,p.height);resolution=p.width;}
            command=0;
            if(selfTest){face=frames<120||frames>=180;if(frames>=180)distance=3.f;if(frames>=240)brightness=.6f;}
            if(face!=previousFace||point!=previousPoint||distance!=previousDistance||brightness!=previousBrightness||resolution!=previousResolution){auto replacement=chart(gpu,face,distance,brightness,resolution,point);gameGPUFreeTexture(texture);texture=replacement;}
            gameGPUUIFilter(gpu,point);gameGPUUIBrightness(gpu,brightness);const float clear[]={.025f,.028f,.035f,1};gameGPUBegin(gpu,clear);
            if(valid){const seated::Orientation h{anchor.direction(column(head,0)),anchor.direction(column(head,1)),anchor.direction(column(head,2))};
                const auto delta=anchor.direction(column(head,3)-anchor.position);
                for(int e=0;e<2;++e){const auto camera=seated::composeEye(seated::Camera{},h,delta,basis(eyes[e]),column(eyes[e],3),48.f);
                    const int index[]={0,1,2,0,2,3};const float u[]={0,1,1,0},v[]={0,0,1,1};GameVertex verts[6]{};
                    for(int i=0;i<6;++i){int n=index[i];const float d=distance*48.f,w=d*1.15f,height=w*.75f;
                        const auto p=face?seated::hudEyePoint(basis(eyes[e]),column(eyes[e],3),u[n],v[n],d,w,height):camera.viewPoint(seated::hudPoint(seated::Camera{},u[n],v[n],d,w,height));
                        const auto clip=seated::projectUnrealView(p,tangents[e]);auto& out=verts[i];out.x=clip.x;out.y=clip.y;out.z=clip.w*.5f;out.w=clip.w;out.u=u[n];out.v=v[n];out.r=out.g=out.b=out.a=1;}
                    gameGPUDraw(gpu,e,verts,6,texture,nullptr,0,true);}}
            if(gameGPUFinish(gpu,!desktop,!hidden))++submitted;++frames;
            if(!captures.empty()&&((selfTest&&frames%60==0)||(!selfTest&&frames==120))){const auto prefix=captures+"/calibration-"+std::to_string(frames);gameGPUCapture(gpu,prefix.c_str());++captured;}
            if(frames%60==0){wchar_t status[180];swprintf_s(status,L"Calibration | %s | %.1fm | %dpx | brightness %d%% | %s",face?L"face-relative":L"world-fixed",distance,resolution,static_cast<int>(std::lround(brightness*100)),point?L"point":L"linear");SetWindowTextW(window,status);}
            if((selfTest&&frames>=300)||(seconds&&std::chrono::duration<double>(std::chrono::steady_clock::now()-started).count()>=seconds))break;
        }
        std::cout<<"Complete frames="<<frames<<" captures="<<captured<<" headsetSubmissions="<<submitted<<"\n";
        gameGPUFreeTexture(texture);texture=nullptr;gameGPUDestroy(gpu);gpu=nullptr;if(window)DestroyWindow(window);if(vrReady)vr::VR_Shutdown();return selfTest&&captured!=5?1:0;
    }catch(const std::exception& e){std::cerr<<"Calibration error: "<<e.what()<<"\n";if(texture)gameGPUFreeTexture(texture);if(gpu)gameGPUDestroy(gpu);if(window)DestroyWindow(window);if(vrReady)vr::VR_Shutdown();return 1;}
}
