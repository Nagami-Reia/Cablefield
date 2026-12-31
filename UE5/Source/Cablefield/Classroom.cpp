#include "Classroom.h"
#include "Contracts.h"
#include "Blueprint/WidgetTree.h"
#include "Components/TextBlock.h"
#include "Components/StaticMeshComponent.h"
#include "Camera/CameraActor.h"
#include "Camera/CameraComponent.h"
#include "Engine/Canvas.h"
#include "Engine/StaticMeshActor.h"
#include "Engine/World.h"
#include "EnhancedInputComponent.h"
#include "EnhancedInputSubsystems.h"
#include "InputMappingContext.h"
#include "InputAction.h"
#include "DrawDebugHelpers.h"
#include "Materials/MaterialInterface.h"

using namespace CF;
ACablefieldMode::ACablefieldMode()
{
    PlayerControllerClass=AClassController::StaticClass();
    HUDClass=AClassHUD::StaticClass();
    DefaultPawnClass=nullptr;
}
void UClassPanel::NativeOnInitialized()
{
    Super::NativeOnInitialized();
    auto* Label=WidgetTree->ConstructWidget<UTextBlock>();
    WidgetTree->RootWidget=Label;
    auto Font=Label->GetFont();
    Font.Size=13;
    Label->SetFont(Font);
    Label->SetShadowOffset({1,2});
    Label->SetShadowColorAndOpacity(FLinearColor::Black);
    Label->SetColorAndOpacity(FLinearColor(.91f,1,.97f));
}
void UClassPanel::Update(const FString& Label)
{
    CastChecked<UTextBlock>(WidgetTree->RootWidget)->SetText(FText::FromString(Label));
}
float AClassController::BatteryPercent() const { return Views::Device(Model.State(),Model.State().Phone).Battery.Percent; }
void AClassController::ToggleDevice() { Model.Submit(EOperation::Switch); }

void AClassController::BindKeys()
{
    UEnhancedInputComponent* Input=CastChecked<UEnhancedInputComponent>(InputComponent);
    Context=NewObject<UInputMappingContext>(this);
    TArray<FString> Defaults={TEXT("One"),TEXT("C"),TEXT("R"),TEXT("Tab"),TEXT("H"),TEXT("SpaceBar"),TEXT("B"),
        TEXT("Up"),TEXT("Down"),TEXT("Left"),TEXT("Right"),TEXT("P"),TEXT("E"),TEXT("T"),TEXT("N"),
        TEXT("W"),TEXT("S"),TEXT("A"),TEXT("D"),TEXT("F3"),TEXT("F5"),TEXT("F9")};
    TSet<FKey> Used;
    for(int32 I=0;I<Defaults.Num();++I) {
        FString Name=Defaults[I];
        GConfig->GetString(TEXT("Cablefield.Keys"),*Defaults[I],Name,GGameIni);
        FKey K{FName(*Name)};
        if (!K.IsValid() || Used.Contains(K)) {
            UE_LOG(LogTemp,Warning,TEXT("Invalid or conflicting key %s for %s"),*Name,*Defaults[I]);
            continue;
        }
        Used.Add(K);
        auto* Action=NewObject<UInputAction>(Context);
        Action->ValueType=EInputActionValueType::Boolean;
        Context->MapKey(Action,K);
        if (I>=15 && I<=18) {
            Input->BindAction(Action,ETriggerEvent::Started,this,&AClassController::Direction,I-15,1);
            Input->BindAction(Action,ETriggerEvent::Completed,this,&AClassController::Direction,I-15,-1);
        } else Input->BindAction(Action,ETriggerEvent::Started,this,&AClassController::Key,I);
    }
    ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(GetLocalPlayer())->AddMappingContext(Context,0);
}
void AClassController::Direction(int32 Index,int32 Sign)
{
    Held[Index]=Sign>0;
    Axis=FVector2D(int(Held[3])-int(Held[2]),int(Held[1])-int(Held[0]));
    Model.Submit(EOperation::Move,Axis);
}
void AClassController::Key(int32 Index)
{
    FString Path=FPaths::ProjectSavedDir()/TEXT("Classroom.json");
    if(Index==19) {
        Debug=!Debug;
        if(GetWorld()->GetGameViewport()) ConsoleCommand(TEXT("show Navigation"));
    }
    else if(Index==20) FFileHelper::SaveStringToFile(Model.Save(),*Path);
    else if(Index==21) {
        FString Json;
        if(FFileHelper::LoadFileToString(Json,*Path) && Model.Restore(Json)) Model.Submit(EOperation::Move,Axis);
    } else Model.Submit(EOperation(Index));
}
static UMaterialInterface* Palette(const TCHAR* Name)
{
    return LoadObject<UMaterialInterface>(nullptr,*FString::Printf(TEXT("/Game/Cablefield/Materials/%s.%s"),Name,Name));
}
void AClassController::Populate()
{
    auto* Cube=LoadObject<UStaticMesh>(nullptr,TEXT("/Engine/BasicShapes/Cube.Cube"));
    auto Box=[&](FVector P,FVector Size,const TCHAR* Color,FRotator Rot=FRotator::ZeroRotator){
        auto* A=GetWorld()->SpawnActor<AStaticMeshActor>(P,Rot);
        A->SetMobility(EComponentMobility::Movable);
        A->GetStaticMeshComponent()->SetStaticMesh(Cube);
        A->GetStaticMeshComponent()->SetMaterial(0,Palette(Color));
        A->SetActorScale3D(Size/100);
        A->SetActorEnableCollision(false);
        return A;
    };
    for(int32 I=0;I<2;++I) {
        People.Add(Box({0,0,85},{35,46,106},I?TEXT("Amber"):TEXT("Board")));
        People.Add(Box({0,0,154},{31,31,32},TEXT("Oak")));
        People.Add(Box({0,0,16},{28,32,32},TEXT("Slate")));
    }
    CableLine=Box({0,0,1},{100,2,2},TEXT("Amber"));
    Strip=Box({0,0,3},{32,9,6},TEXT("Chalk"));
    const auto Def=DeviceDefinition::Read(DeviceCategory::Laptop);
    double D=Def.BodyCm.X,W=Def.BodyCm.Y,H=Def.BodyCm.Z,Ratio=Def.Aspect,Angle=Def.OpenDegrees;
    FVector Origin(-235,0,76);
    auto* Body=Box(Origin+FVector(0,0,H/2),Def.BodyCm,*Def.Material);
    if(!Def.Mesh.IsEmpty()) {
        if(auto* Replacement=LoadObject<UStaticMesh>(nullptr,*Def.Mesh)) {
            FVector Bounds=Replacement->GetBoundingBox().GetSize();
            if(Bounds.GetMin()>.01) {
                Body->GetStaticMeshComponent()->SetStaticMesh(Replacement);
                Body->SetActorScale3D(Def.BodyCm/Bounds);
            }
        }
    }
    Body->SetActorEnableCollision(true);
    Body->GetStaticMeshComponent()->SetCollisionEnabled(ECollisionEnabled::QueryOnly);
    Box(Origin+Def.ConnectorCm,{2,1,.6},TEXT("Amber"));
    Box({-232,0,76.2+H},{D*.44,W*.86,.4},TEXT("Terrazzo"));
    Box({-235-D*.31,0,76.2+H},{D*.26,W*.36,.4},TEXT("Chalk"));
    FVector Hinge(-235+D*.5,0,77+H);
    Box(Hinge,{2,W,2},TEXT("Slate"));
    FRotator Tilt(90-Angle,0,0);
    FVector Center=Hinge+Tilt.RotateVector({0,0,W/Ratio*.5});
    Box(Center,{1,W,W/Ratio},TEXT("Slate"),Tilt);
    Screen=Box(Center-Tilt.Vector()*.6,{.2,W-2,W/Ratio-2},TEXT("Sky"),Tilt);
    const auto Phone=DeviceDefinition::Read(DeviceCategory::Phone);
    Box({-236,32,76+Phone.BodyCm.Z/2},Phone.BodyCm,*Phone.Material);
    Box({-236,32,76.1+Phone.BodyCm.Z},{Phone.BodyCm.X-1,Phone.BodyCm.Y-1,.2},TEXT("Sky"));
}
void AClassController::BeginPlay()
{
    Super::BeginPlay();
    if(!IsLocalController() || !Model.Start()) { UE_LOG(LogTemp,Error,TEXT("Classroom initialization failed")); return; }
    bAutoManageActiveCameraTarget=false;
    auto* Camera=GetWorld()->SpawnActor<ACameraActor>(FVector(-850,0,840),FRotator(-43,0,0));
    Camera->GetCameraComponent()->FieldOfView=67;
    Camera->GetCameraComponent()->bConstrainAspectRatio=false;
    SetViewTarget(Camera);
    Populate();
    BindKeys();
    Panel=CreateWidget<UClassPanel>(this);
    Panel->AddToViewport();
    Panel->SetPositionInViewport({32,26},false);
    Model.Occluded=[this](FVector2D A,FVector2D B) {
        return GetWorld()->LineTraceTestByChannel(World(A,150),World(B,130),ECC_Visibility);
    };
    Model.Blocked=[this](FVector2D P) {
        return GetWorld()->OverlapBlockingTestByChannel(World(P,80),FQuat::Identity,ECC_WorldStatic,FCollisionShape::MakeCapsule(23,78));
    };
    RenderState();
    UE_LOG(LogTemp,Display,TEXT("CF_READY Classroom %s"),*Model.Rules().Name);
}
void AClassController::PlayerTick(float DeltaTime)
{
    Super::PlayerTick(DeltaTime);
    if (!Panel) return;
    if(Model.State().Stage()==EClassPhase::Active && !Model.State().Axis.Equals(Axis.GetSafeNormal()) && Model.State().Queue.IsEmpty())
        Model.Submit(EOperation::Move,Axis);
    Model.Advance(DeltaTime);
    RenderState();
}
void AClassController::RenderState()
{
    const auto& S=Model.State();
    for(int32 I=0;I<2;++I) {
        auto P=I?S.Teacher:S.Player;
        People[I*3]->SetActorLocation(World(P,85));
        People[I*3+1]->SetActorLocation(World(P,154));
        People[I*3+2]->SetActorLocation(World(P,16));
    }
    Strip->SetActorLocation(World(S.StripPos,3));
    FVector A=World(Model.Cable().Outlet.Pos,1.5),B=World(S.StripPos,1.5);
    if (!S.Wall) A.Y-=32;
    if (!S.Strip) B.Y+=28;
    CableLine->SetActorLocationAndRotation((A+B)/2,(B-A).Rotation());
    CableLine->SetActorScale3D({(B-A).Size()/100,.025,.025});
    Screen->SetActorHiddenInGame(S.Hidden || S.Phone || !S.On());
    const TCHAR* Phase[]={TEXT("SETUP"),TEXT("PREP"),TEXT("BELL"),TEXT("ACTIVE"),TEXT("RESULT"),TEXT("BREAK"),TEXT("END")};
    Panel->Update(FString::Printf(TEXT("CABLEFIELD    /    %02d    %s      %s  %05.2f s      HP %.0f      Alert %.0f%%      %s %.0f%%      %s      %s"),
        S.Round+1,*Model.Rules().Name,Phase[S.Phase],S.Left*.05,S.HP,S.Suspicion,S.Phone?TEXT("Phone"):TEXT("Laptop"),BatteryPercent(),
        S.Power()?TEXT("AC"):S.Tripped?TEXT("TRIP"):TEXT("BAT"),S.Hidden?TEXT("HIDDEN"):*S.Outcome));
    if(Debug) {
        const auto& C=Model.Rules();
        FVector Forward=World({FMath::Sin(S.Yaw),FMath::Cos(S.Yaw)}).GetSafeNormal();
        DrawDebugCone(GetWorld(),World(S.Teacher,125),Forward,C.Range*100,FMath::DegreesToRadians(C.HalfDeg),.1f,16,FColor::Yellow);
        for(int32 I=0;I<C.Route.Num();++I) DrawDebugLine(GetWorld(),World(C.Route[I],8),World(C.Route[(I+1)%C.Route.Num()],8),FColor::Cyan,false,-1,0,3);
    }
}
void AClassHUD::DrawHUD()
{
    Super::DrawHUD();
    auto* PC=Cast<AClassController>(PlayerOwner);
    if(!PC || !Canvas) return;
    auto& M=PC->Model;
    auto& S=M.State();
    float Width=Canvas->SizeX,Height=Canvas->SizeY;
    FLinearColor Ink(.008f,.025f,.04f,.94f),Mint(.16f,1,.72f),White=FLinearColor::White;
    DrawRect(Ink,0,0,Width,64);
    DrawRect(Mint,16,19,4,26);
    DrawRect(Ink,0,Height-69,Width,69);
    DrawText(TEXT("WASD  Walk      E  Move strip      1 / C  Cable ends      R  Breaker      B  Wi-Fi      TAB  Device      H  Hide      F3  Debug"),White,24,Height-58,nullptr,1.15f);
    DrawText(FString::Printf(TEXT("SPACE  Pulse  %.0f/40     Arrows  Snake     P  Pause     T  Retry     N  Next     F5 / F9  Save / Load       Score %d    $%d"),S.Energy,S.Score,S.Cash),Mint,24,Height-32,nullptr,1.1f);
    if(S.Phone && !S.Hidden && S.On()) {
        float K=FMath::Min(16.f,(Height-210)/16),X=Width-14*K-42,Y=124;
        DrawRect(Ink,X-12,Y-46,14*K+24,16*K+58);
        DrawText(FString::Printf(TEXT("SIGNAL    /    %d    %s"),S.Snake.Points,S.Snake.Paused?TEXT("PAUSED"):S.Snake.Crash>0?TEXT("CRASH"):TEXT("")),Mint,X,Y-30);
        auto Cell=[&](FIntPoint P,FLinearColor Color){ if(P.X>=0) DrawRect(Color,X+P.X*K,Y+P.Y*K,K-1,K-1); };
        for(auto P:S.Snake.Body) Cell(P,Mint);
        Cell(S.Snake.Food,FLinearColor(1,.35f,.08f)); Cell(S.Snake.Bonus,White);
    }
    if(!S.Outcome.IsEmpty()) {
        DrawRect(Ink,Width/2-160,Height/2-44,320,88);
        DrawText(S.Outcome,Mint,Width/2-132,Height/2-30,nullptr,1.6f);
        DrawText(S.Outcome==TEXT("CAUGHT")?TEXT("T   Retry"):S.Round==3?TEXT("Course complete    T   Replay"):TEXT("N   Next class     T   Replay"),White,Width/2-132,Height/2+6);
    }
    if(PC->Debug) {
        DrawRect(Ink,16,80,330,210);
        DrawText(FString::Printf(TEXT("Tick %d   RNG %d / %d\n01 player   02 teacher   HP %.0f\n03 wall %d -> %.2f m -> 04 strip %d\n%.1f A    %.1f C    %.0f ms    %.1f%% loss\nQueue %d   seq %d   events %d"),
            S.Tick,S.GameSeed,S.NetworkSeed,S.HP,S.Wall,M.Cable().RouteM(),S.Strip,S.Amps,S.Heat,S.Ping,100*S.Loss,S.Queue.Num(),S.Serial,S.Events.Num()),Mint,30,94);
        for(int I=0;I<4 && I<S.Events.Num();++I) {
            const auto& E=S.Events[S.Events.Num()-1-I];
            DrawText(FString::Printf(TEXT("%d    #%d    %s   %.1f"),E.Tick,E.Cause,*E.Kind,E.Value),White,30,192+I*20);
        }
    }
}
