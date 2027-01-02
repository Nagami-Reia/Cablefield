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

ARoundsMode::ARoundsMode()
{
    DefaultPawnClass = nullptr;
    HUDClass = ARoundsHUD::StaticClass();
}

void ARoundsHUD::FailBridge(const TCHAR* Reason)
{
    bFailed=true;
    UE_LOG(LogTemp, Error, TEXT("RoundsBridge failure=%s elapsed=%.3fs bytes=%d shot=%d"),
        Reason, FPlatformTime::Seconds()-Started, Received, Shot);
    FPlatformMisc::RequestExit(false);
}

void ARoundsHUD::DrawHUD()
{
    Super::DrawHUD();
    if(bFailed) return;
    const bool bCapture=FParse::Param(FCommandLine::Get(),TEXT("CFCapture"));
    const double Now=FPlatformTime::Seconds();
    constexpr int W=1280, H=800;
    if(!Peer)
    {
        int32 Port=0;
        if(!FParse::Value(FCommandLine::Get(),TEXT("RoundsPort="),Port) || Port<1 || Port>65535)
        {
            DrawText(TEXT("Launch with UE5/Run.ps1"),FLinearColor::White,40,40);
            return;
        }
        Started=Now;
        auto* Net=ISocketSubsystem::Get(PLATFORM_SOCKETSUBSYSTEM);
        auto Address=Net->CreateInternetAddr();
        Address->SetIp(0x7f000001);
        Address->SetPort(Port);
        Peer=Net->CreateSocket(NAME_Stream,TEXT("PlayableRounds"),Address->GetProtocolType());
        if(!Peer || !Peer->Connect(*Address))
        {
            FailBridge(TEXT("connect"));
            return;
        }
        Peer->SetNonBlocking(true);
        Peer->SetNoDelay(true);
        Progress=Now;
        UE_LOG(LogTemp, Display, TEXT("RoundsBridge connected port=%d"), Port);
    }
    if(Now-Progress > (Frame ? 15.0 : 45.0))
    {
        FailBridge(Frame ? TEXT("stream-stalled") : TEXT("first-frame-timeout"));
        return;
    }
    if(bCapture && Frame && Now-LastFrame>10.0)
    {
        FailBridge(TEXT("capture-frame-timeout"));
        return;
    }
    if(Bytes.IsEmpty()) Bytes.SetNumUninitialized(W*H*4);
    uint32 Available=0;
    if(Peer->HasPendingData(Available))
    {
        int32 N=0;
        if(Peer->Recv(Bytes.GetData()+Received,Bytes.Num()-Received,N) && N>0)
        {
            Received+=N;
            Progress=Now;
        }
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
                NextShot=Now+1.5;
                UE_LOG(LogTemp, Display, TEXT("RoundsBridge first-frame seconds=%.3f"), Now-Started);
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
    if (!bCapture && Scale>0 && PlayerOwner->GetMousePosition(MX,MY))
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
        if(bCapture) return;
        if(PlayerOwner->WasInputKeyJustPressed(Key)) Pending+=Name+TEXT(" 1\n");
        if(PlayerOwner->WasInputKeyJustReleased(Key)) Pending+=Name+TEXT(" 0\n");
    };
    for(const auto& Pair:Keys) Send(Pair.Key,Pair.Value);
    for(const FKey& Key:{EKeys::Enter,EKeys::Tab,EKeys::Left,EKeys::Right,EKeys::Up,EKeys::Down,EKeys::BackSpace})
        Send(Key,Key.ToString());
    for(TCHAR Letter='A';Letter<='Z';++Letter)
    {
        const FString Name=FString::Chr(Letter);
        Send(FKey(*Name),Name);
    }
    if(bCapture)
    {
        if(Now-Started>120.0)
        {
            FailBridge(TEXT("capture-timeout"));
            return;
        }
        static const TCHAR* Steps[]={TEXT("Enter"),nullptr,TEXT("F"),nullptr,nullptr,TEXT("2"),TEXT("Tab")};
        if(LastFrame>=NextShot && !FScreenshotRequest::IsScreenshotRequested())
        {
            NextShot=LastFrame+1.5;
            UE_LOG(LogTemp, Display, TEXT("RoundsBridge capture step=%d elapsed=%.3f"), Shot, Now-Started);
            if(Shot<11) FScreenshotRequest::RequestScreenshot(FPaths::ProjectSavedDir()/FString::Printf(TEXT("Round%d.png"),Shot),false,false);
            if(Shot==1) Pending+=TEXT("move 994 592\nleftclick 1\nleftclick 0\nmove 1096 715\nleftclick 1\nleftclick 0\n");
            else if(Shot==3) Pending+=TEXT("move 1050 162\nleftclick 1\nleftclick 0\n");
            else if(Shot==4) Pending+=TEXT("Z 1\nZ 0\nSpace 1\nSpace 0\n");
            else if(Shot<7) Pending+=FString(Steps[Shot])+TEXT(" 1\n")+Steps[Shot]+TEXT(" 0\n");
            else if(Shot==7) Pending+=TEXT("H 1\nH 0\nB 1\nB 0\n");
            else if(Shot==8) Pending+=TEXT("move 511 400\nleftclick 1\nleftclick 0\n");
            else if(Shot==9) Pending+=TEXT("move 547 390\nleftclick 1\nmove 547 425\nleftclick 0\n");
            if(++Shot==12) FPlatformMisc::RequestExit(false);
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


#if WITH_EDITOR
#include "EditorFramework/AssetImportData.h"
void ARoundsMode::ClearCableTextureSource()
{
    auto* Texture=LoadObject<UTexture2D>(nullptr,TEXT("/Game/Cablefield/Infrastructure/WhiteCable/Weave_N.Weave_N"));
    if(Texture)
    {
        Texture->Modify();
        Texture->AssetImportData=NewObject<UAssetImportData>(Texture);
        Texture->MarkPackageDirty();
    }
}
#endif
