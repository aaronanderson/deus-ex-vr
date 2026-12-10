#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <dbghelp.h>
#include <filesystem>
#include <fstream>
#include <string>
#include <iostream>

int wmain(int argc,wchar_t** argv){
    if(argc!=4){std::cerr<<"Usage: crash_monitor EXE WORKDIR REPORTDIR\n";return 2;}
    std::filesystem::create_directories(argv[3]);std::ofstream log(std::filesystem::path(argv[3])/L"debug-stack.txt");
    SetErrorMode(SEM_FAILCRITICALERRORS|SEM_NOGPFAULTERRORBOX);
    std::wstring command=L"\""+std::wstring(argv[1])+L"\" INI=DeusExVR-desktop.ini USERINI=VRDesktopUser.ini LOG=VR-save-load-debugger.log -windowed -localdata -skipdialog";
    STARTUPINFOW startup{};startup.cb=sizeof(startup);PROCESS_INFORMATION process{};
    if(!CreateProcessW(argv[1],command.data(),nullptr,nullptr,FALSE,DEBUG_ONLY_THIS_PROCESS,nullptr,argv[2],&startup,&process)){std::cerr<<"CreateProcess failed "<<GetLastError()<<"\n";return 3;}
    SymSetOptions(SYMOPT_UNDNAME|SYMOPT_DEFERRED_LOADS|SYMOPT_LOAD_LINES);SymInitialize(process.hProcess,nullptr,FALSE);
    bool done=false;DWORD code=0;const ULONGLONG deadline=GetTickCount64()+30000;
    while(!done){DEBUG_EVENT event{};
        if(!WaitForDebugEvent(&event,500)){if(GetTickCount64()>deadline){log<<"Diagnostic timeout\n";TerminateProcess(process.hProcess,124);code=124;}continue;}
        DWORD status=DBG_CONTINUE;
        if(event.dwDebugEventCode==CREATE_PROCESS_DEBUG_EVENT){auto& d=event.u.CreateProcessInfo;
            SymLoadModuleExW(process.hProcess,d.hFile,argv[1],nullptr,(DWORD64)d.lpBaseOfImage,0,nullptr,0);if(d.hFile)CloseHandle(d.hFile);
        }else if(event.dwDebugEventCode==LOAD_DLL_DEBUG_EVENT){auto& d=event.u.LoadDll;
            SymLoadModuleExW(process.hProcess,d.hFile,nullptr,nullptr,(DWORD64)d.lpBaseOfDll,0,nullptr,0);if(d.hFile)CloseHandle(d.hFile);
        }else if(event.dwDebugEventCode==EXCEPTION_DEBUG_EVENT){auto& d=event.u.Exception;const DWORD exception=d.ExceptionRecord.ExceptionCode;
            status=exception==EXCEPTION_BREAKPOINT?DBG_CONTINUE:DBG_EXCEPTION_NOT_HANDLED;
            if(exception==EXCEPTION_ACCESS_VIOLATION||exception==EXCEPTION_ILLEGAL_INSTRUCTION){
                HANDLE thread=OpenThread(THREAD_GET_CONTEXT|THREAD_QUERY_INFORMATION,FALSE,event.dwThreadId);CONTEXT context{};context.ContextFlags=CONTEXT_FULL;GetThreadContext(thread,&context);
                log<<"Exception 0x"<<std::hex<<exception<<" firstChance="<<d.dwFirstChance<<" address="<<d.ExceptionRecord.ExceptionAddress<<" ecx="<<context.Ecx<<" edx="<<context.Edx<<"\n";
                STACKFRAME64 frame{};frame.AddrPC.Offset=context.Eip;frame.AddrPC.Mode=AddrModeFlat;frame.AddrFrame.Offset=context.Ebp;frame.AddrFrame.Mode=AddrModeFlat;frame.AddrStack.Offset=context.Esp;frame.AddrStack.Mode=AddrModeFlat;
                for(int i=0;i<50;++i){char storage[sizeof(SYMBOL_INFO)+1024]{};auto symbol=(SYMBOL_INFO*)storage;symbol->SizeOfStruct=sizeof(SYMBOL_INFO);symbol->MaxNameLen=1023;DWORD64 displacement=0;
                    log<<std::hex<<frame.AddrPC.Offset;
                    if(SymFromAddr(process.hProcess,frame.AddrPC.Offset,&displacement,symbol))log<<" "<<symbol->Name<<"+"<<displacement;
                    IMAGEHLP_MODULE64 module{};module.SizeOfStruct=sizeof(module);if(SymGetModuleInfo64(process.hProcess,frame.AddrPC.Offset,&module))log<<" ["<<module.ModuleName<<"+"<<(frame.AddrPC.Offset-module.BaseOfImage)<<"]";
                    log<<"\n";if(!StackWalk64(IMAGE_FILE_MACHINE_I386,process.hProcess,thread,&frame,&context,nullptr,SymFunctionTableAccess64,SymGetModuleBase64,nullptr))break;
                }
                DWORD values[64]{};SIZE_T read=0;ReadProcessMemory(process.hProcess,(void*)context.Esp,values,sizeof(values),&read);log<<"Stack words:";for(size_t i=0;i<read/4;++i)log<<" "<<std::hex<<values[i];log<<"\n";log.flush();CloseHandle(thread);
                if(!d.dwFirstChance){auto dump=std::filesystem::path(argv[3])/L"crash.dmp";HANDLE file=CreateFileW(dump.c_str(),GENERIC_WRITE,0,nullptr,CREATE_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
                    MiniDumpWriteDump(process.hProcess,process.dwProcessId,file,MiniDumpNormal,nullptr,nullptr,nullptr);CloseHandle(file);TerminateProcess(process.hProcess,exception);code=exception;status=DBG_CONTINUE;}
            }
        }else if(event.dwDebugEventCode==EXIT_PROCESS_DEBUG_EVENT){code=event.u.ExitProcess.dwExitCode;log<<"Exit 0x"<<std::hex<<code<<"\n";done=true;}
        ContinueDebugEvent(event.dwProcessId,event.dwThreadId,status);
    }
    SymCleanup(process.hProcess);CloseHandle(process.hThread);CloseHandle(process.hProcess);return (int)code;
}
