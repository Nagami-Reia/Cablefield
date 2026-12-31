#include "Rounds.h"
#include "Engine/Canvas.h"
#include "Engine/Texture2D.h"
#include "GameFramework/PlayerController.h"
#include "UnrealClient.h"
#include "SocketSubsystem.h"
#include "Sockets.h"
#include "IPAddress.h"

void ARoundsHUD::EndPlay(const EEndPlayReason::Type Reason)
{
    if(Peer)
    {
        Peer->Close();
        ISocketSubsystem::Get(PLATFORM_SOCKETSUBSYSTEM)->DestroySocket(Peer);
        Peer=nullptr;
    }
    Super::EndPlay(Reason);
}

ACablefieldMode::ACablefieldMode()
{
    DefaultPawnClass = nullptr;
    HUDClass = ARoundsHUD::StaticClass();
}

void ARoundsHUD::DrawHUD()
{
    Super::DrawHUD();
    constexpr int W=1280, H=800;
    if(!Peer)
    {
        int32 Port=0;
        if(!FParse::Value(FCommandLine::Get(),TEXT("RoundsPort="),Port) || Port<1 || Port>65535)
        {
            DrawText(TEXT("Launch with UE5/Run.ps1"),FLinearColor::White,40,40);
            return;
        }
        auto* Net=ISocketSubsystem::Get(PLATFORM_SOCKETSUBSYSTEM);
        auto Address=Net->CreateInternetAddr();
        Address->SetIp(0x7f000001);
        Address->SetPort(Port);
        Peer=Net->CreateSocket(NAME_Stream,TEXT("PlayableRounds"),Address->GetProtocolType());
        if(!Peer || !Peer->Connect(*Address))
        {
            FPlatformMisc::RequestExit(false);
            return;
        }
        Peer->SetNonBlocking(true);
        Peer->SetNoDelay(true);
        Started=FPlatformTime::Seconds();
    }
    if(FPlatformTime::Seconds()-Started>30 && (!Frame || FParse::Param(FCommandLine::Get(),TEXT("CFCapture"))))
    {
        FPlatformMisc::RequestExit(false);
        return;
    }
    if(Frame && FPlatformTime::Seconds()-LastFrame>10)
    {
        DrawText(TEXT("PlayableRounds disconnected. Restart Run.ps1."),FLinearColor::White,40,40);
        return;
    }
    if(Bytes.IsEmpty()) Bytes.SetNumUninitialized(W*H*4);
    uint32 Available=0;
    if(Peer->HasPendingData(Available))
    {
        int32 N=0;
        if(Peer->Recv(Bytes.GetData()+Received,Bytes.Num()-Received,N)) Received+=N;
        if(Received==Bytes.Num())
        {
            LastFrame=FPlatformTime::Seconds();
            Received=0;
            Pending+=TEXT("next\n");
            if (!Frame)
            {
                Frame = UTexture2D::CreateTransient(W,H,PF_R8G8B8A8);
                Frame->SRGB=true;
                Frame->UpdateResource();
                Started=FPlatformTime::Seconds();
                PlayerOwner->SetInputMode(FInputModeGameAndUI().SetHideCursorDuringCapture(false));
                PlayerOwner->bShowMouseCursor=true;
            }
            static FUpdateTextureRegion2D Area(0,0,0,0,W,H);
            auto* Upload = new TArray<uint8>(MoveTemp(Bytes));
            Frame->UpdateTextureRegions(0,1,&Area,W*4,4,Upload->GetData(),
                [Upload](uint8*,const FUpdateTextureRegion2D*){delete Upload;});
        }
    }
    if (!Frame)
    {
        DrawText(TEXT("Waiting for PlayableRounds ..."), FLinearColor::White,40,40);
        return;
    }
    const float Scale=FMath::Min(Canvas->SizeX/float(W),Canvas->SizeY/float(H));
    const float X=(Canvas->SizeX-W*Scale)/2,Y=(Canvas->SizeY-H*Scale)/2;
    DrawTexture(Frame,X,Y,W*Scale,H*Scale,0,0,1,1,FLinearColor::White,BLEND_Opaque);
    float MX,MY;
    if (Scale>0 && PlayerOwner->GetMousePosition(MX,MY))
    {
        FVector2D Point((MX-X)/Scale,(MY-Y)/Scale);
        if (Point!=Last)
        {
            Pending+=FString::Printf(TEXT("move %d %d\n"),int(Point.X),int(Point.Y));
            Last=Point;
        }
    }
    static const TMap<FKey,FString> Keys = {
        {EKeys::One,TEXT("1")},{EKeys::Two,TEXT("2")},{EKeys::Three,TEXT("3")},{EKeys::Four,TEXT("4")},
        {EKeys::SpaceBar,TEXT("Space")},{EKeys::LeftMouseButton,TEXT("leftclick")},
        {EKeys::RightMouseButton,TEXT("rightclick")},{EKeys::Escape,TEXT("Escape")}
    };
    auto Send=[&](FKey Key,FString Name){
        if(PlayerOwner->WasInputKeyJustPressed(Key)) Pending+=Name+TEXT(" 1\n");
        if(PlayerOwner->WasInputKeyJustReleased(Key)) Pending+=Name+TEXT(" 0\n");
    };
    for(const auto& Pair:Keys) Send(Pair.Key,Pair.Value);
    for(const FKey& Key:{EKeys::Enter,EKeys::Tab,EKeys::Left,EKeys::Right,EKeys::Up,EKeys::Down,
        EKeys::A,EKeys::B,EKeys::C,EKeys::D,EKeys::F,EKeys::H,EKeys::M,EKeys::P,EKeys::Q,EKeys::R,EKeys::S,EKeys::W,EKeys::Z})
        Send(Key,Key.ToString());
    if(FParse::Param(FCommandLine::Get(),TEXT("CFCapture")))
    {
        static const TCHAR* Steps[]={TEXT("Enter"),TEXT("F"),TEXT("2"),TEXT("Tab")};
        if(FPlatformTime::Seconds()-Started>2*(Shot+1))
        {
            if(Shot<5) FScreenshotRequest::RequestScreenshot(FPaths::ProjectSavedDir()/FString::Printf(TEXT("Round%d.png"),Shot),false,false);
            if(Shot<4) Pending+=FString(Steps[Shot])+TEXT(" 1\n")+Steps[Shot]+TEXT(" 0\n");
            if(++Shot==6) FPlatformMisc::RequestExit(false);
        }
    }
    if(!Pending.IsEmpty())
    {
        FTCHARToUTF8 Data(*Pending);
        int32 Sent=0;
        if(Peer->Send(reinterpret_cast<const uint8*>(Data.Get()),Data.Length(),Sent))
            Pending.RightChopInline(Sent);
    }
}
