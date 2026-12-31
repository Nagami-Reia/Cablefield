#include "WhiteCable.h"
#include "Components/SplineMeshComponent.h"
#include "Components/BoxComponent.h"
#include "UObject/ConstructorHelpers.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInterface.h"

AWhiteCable::AWhiteCable()
{
    SetRootComponent(CreateDefaultSubobject<USceneComponent>(TEXT("CableRoot")));
    static ConstructorHelpers::FObjectFinder<UStaticMesh> Head(TEXT("/Game/Cablefield/Infrastructure/WhiteCable/Plug.Plug"));
    static ConstructorHelpers::FObjectFinder<UStaticMesh> Tube(TEXT("/Game/Cablefield/Infrastructure/WhiteCable/Jacket.Jacket"));
    for(int32 I=0;I<2;++I){
        auto* P=CreateDefaultSubobject<UStaticMeshComponent>(I?TEXT("PlugB"):TEXT("PlugA"));
        P->SetupAttachment(RootComponent);
        P->SetStaticMesh(Head.Object);
        P->SetCollisionEnabled(ECollisionEnabled::NoCollision);
        Plugs.Add(P);
        auto* Box=CreateDefaultSubobject<UBoxComponent>(I?TEXT("GrabB"):TEXT("GrabA"));
        Box->SetupAttachment(P); if(I) GrabEndB=Box;
        Box->SetRelativeLocation(FVector(1.17,0,0));
        Box->SetBoxExtent(FVector(1.2,.56,.29));
        Box->SetCollisionEnabled(ECollisionEnabled::QueryOnly);
        Box->SetCollisionResponseToAllChannels(ECR_Ignore);
        Box->SetCollisionResponseToChannel(ECC_Visibility,ECR_Block);
        Box->ComponentTags.Add(I?TEXT("TipB"):TEXT("TipA"));
    }
    for(int32 I=0;I<8;++I){
        auto* Part=CreateDefaultSubobject<USplineMeshComponent>(*FString::Printf(TEXT("Jacket%d"),I));
        Part->SetMobility(EComponentMobility::Movable);
        Part->SetupAttachment(RootComponent);
        Part->SetStaticMesh(Tube.Object);
        Part->SetCollisionEnabled(ECollisionEnabled::NoCollision);
        Sections.Add(Part);
    }
}
void AWhiteCable::OnConstruction(const FTransform& Transform)
{
    Super::OnConstruction(Transform);
    FVector D=TipB-TipA;
    TipB=TipA+(D.IsNearlyZero()?FVector::ForwardVector:D.GetSafeNormal())*FMath::Clamp(D.Size(),6.,Reach);
    Layout();
}
void AWhiteCable::Layout()
{
    const FVector X=(TipB-TipA).GetSafeNormal();
    const FVector Up=FMath::Abs(X.Z)>.95?FVector::RightVector:FVector::UpVector;
    const FVector Side=FVector::CrossProduct(Up,X).GetSafeNormal();
    const FVector A=TipA+X*2.34,B=TipB-X*HeadB;
    Plugs[0]->SetRelativeLocationAndRotation(A,(-X).Rotation());
    Plugs[1]->SetRelativeLocationAndRotation(B,X.Rotation());
    // Solve the bow height for the remaining textile length.
    double Low=0,High=Reach*.5,H=0;
    auto Pos=[&](double T){return A+(B-A)*T+Side*(H*.5*(1-FMath::Cos(2*UE_DOUBLE_PI*T)));};
    const double Step=1./Sections.Num();
    auto Tan=[&](double T){return (B-A+Side*(H*UE_DOUBLE_PI*FMath::Sin(2*UE_DOUBLE_PI*T)))*Step;};
    for(int32 K=0;K<20;++K){
        H=(Low+High)*.5;
        double Len=0;
        for(int32 I=1;I<=128;++I) Len+=(Pos(I/128.)-Pos((I-1)/128.)).Size();
        if(Len<Reach-2.34-HeadB) Low=H; else High=H;
    }
    for(int32 I=0;I<Sections.Num();++I){
        double T=I*Step;
        Sections[I]->SetSplineUpDir(Up,false);
        Sections[I]->SetStartAndEnd(Pos(T),Tan(T),Pos(T+Step),Tan(T+Step),true);
    }
}
bool AWhiteCable::SetEnd(bool EndB,FVector WorldTip,bool Plugged)
{
    if(WorldTip.ContainsNaN()) return false;
    FVector Local=GetActorTransform().InverseTransformPosition(WorldTip);
    double D=(Local-(EndB?TipA:TipB)).Size();
    if(D<6) return false;
    if(D>Reach+.00001){
        if(Reach>100 && ConnectedB){
            const bool Was=IsPowered();
            ConnectedB=false;
            if(!EndB){
                TipA=Local;
                TipB=TipA+(TipB-TipA).GetSafeNormal()*Reach;
                ConnectedA=Plugged;
            }
            Layout();
            RefreshIndicator();
            if(Was) PowerChanged(false);
        }
        return false;
    }
    bool Before=IsPowered();
    (EndB?TipB:TipA)=Local;
    (EndB?ConnectedB:ConnectedA)=Plugged;
    Layout();
    RefreshIndicator();
    if(Before!=IsPowered()) PowerChanged(IsPowered());
    return true;
}
void AWhiteCable::SetSourceLive(bool Live)
{
    bool Before=IsPowered();
    SourceLive=Live;
    RefreshIndicator();
    if(Before!=IsPowered()) PowerChanged(IsPowered());
}
#if WITH_DEV_AUTOMATION_TESTS
#include "Misc/AutomationTest.h"
#include "Engine/Engine.h"
#include "Engine/World.h"
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FCablePropCheck,"Cablefield.WhiteCable",EAutomationTestFlags::ClientContext|EAutomationTestFlags::EngineFilter)
bool FCablePropCheck::RunTest(const FString& Parameters)
{
    for(auto& Context:GEngine->GetWorldContexts()){
        UWorld* W=Context.World();
        if(!W || !W->IsGameWorld()) continue;
        auto* C=W->SpawnActor<AWhiteCable>(FVector(0,0,400),FRotator::ZeroRotator);
        if(!C) return false;
        TArray<UStaticMeshComponent*> Meshes;
        C->GetComponents(Meshes);
        TestEqual(TEXT("Mesh parts"),Meshes.Num(),10);
        for(auto* M:Meshes) { TestTrue(TEXT("Geometry"),M->GetStaticMesh()!=nullptr); TestTrue(TEXT("Attached"),M->GetAttachParent()==C->GetRootComponent()); }
        C->SetSourceLive(true);
        TestTrue(TEXT("A"),C->SetEnd(false,{-50,0,400},true));
        TestFalse(TEXT("Single end"),C->IsPowered());
        TestTrue(TEXT("B"),C->SetEnd(true,{50,0,400},true));
        TestTrue(TEXT("Powered"),C->IsPowered());
        TestFalse(TEXT("Too long"),C->SetEnd(true,{51,0,400},true));
        TestTrue(TEXT("Slack"),C->SetEnd(true,{20,0,400},false));
        TestFalse(TEXT("Disconnected"),C->IsPowered());
        C->Destroy();
        return true;
    }
    return false;
}
#endif

AMagSafe3Cable::AMagSafe3Cable()
{
    Reach=200; HeadB=1.25;
    TipA=FVector(-100,0,0); TipB=FVector(100,0,0);
    static ConstructorHelpers::FObjectFinder<UStaticMesh> Head(TEXT("/Game/Cablefield/Infrastructure/MagSafe3/MagHead.MagHead"));
    static ConstructorHelpers::FObjectFinder<UStaticMesh> Tube(TEXT("/Game/Cablefield/Infrastructure/MagSafe3/Jacket.Jacket"));
    static ConstructorHelpers::FObjectFinder<UMaterialInterface> Off(TEXT("/Game/Cablefield/Infrastructure/MagSafe3/Off.Off"));
    static ConstructorHelpers::FObjectFinder<UMaterialInterface> Amber(TEXT("/Game/Cablefield/Infrastructure/MagSafe3/Amber.Amber"));
    static ConstructorHelpers::FObjectFinder<UMaterialInterface> Green(TEXT("/Game/Cablefield/Infrastructure/MagSafe3/Green.Green"));
    OffMaterial=Off.Object; ChargingMaterial=Amber.Object; FullMaterial=Green.Object;
    Plugs[1]->SetStaticMesh(Head.Object);
    auto* Box=GrabEndB.Get();
    Box->SetRelativeLocation(FVector(.625,0,0));
    Box->SetBoxExtent(FVector(.65,1,.25));
    for(int32 I=8;I<16;++I){
        auto* Part=CreateDefaultSubobject<USplineMeshComponent>(*FString::Printf(TEXT("Jacket%d"),I));
        Part->SetMobility(EComponentMobility::Movable);
        Part->SetupAttachment(RootComponent);
        Part->SetCollisionEnabled(ECollisionEnabled::NoCollision);
        Sections.Add(Part);
    }
    for(auto& Part:Sections) Part->SetStaticMesh(Tube.Object);
}
void AMagSafe3Cable::SetFullyCharged(bool Full)
{
    FullyCharged=Full;
    RefreshIndicator();
}
void AMagSafe3Cable::RefreshIndicator()
{
    IndicatorState=!IsPowered()?TEXT("Off"):FullyCharged?TEXT("Green"):TEXT("Amber");
    Plugs[1]->SetMaterial(4,!IsPowered()?OffMaterial.Get():FullyCharged?FullMaterial.Get():ChargingMaterial.Get());
}
#if WITH_DEV_AUTOMATION_TESTS
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FMagPropCheck,"Cablefield.MagSafe3",EAutomationTestFlags::ClientContext|EAutomationTestFlags::EngineFilter)
bool FMagPropCheck::RunTest(const FString& Parameters)
{
    for(auto& Context:GEngine->GetWorldContexts()){
        UWorld* W=Context.World();
        if(!W || !W->IsGameWorld()) continue;
        auto* C=W->SpawnActor<AMagSafe3Cable>(FVector(0,0,400),FRotator::ZeroRotator);
        if(!C) return false;
        TArray<UStaticMeshComponent*> Meshes;
        C->GetComponents(Meshes);
        TestEqual(TEXT("Segments and plugs"),Meshes.Num(),18);
        for(auto* M:Meshes) { TestTrue(TEXT("Geometry"),M->GetStaticMesh()!=nullptr); TestTrue(TEXT("Attached"),M->GetAttachParent()==C->GetRootComponent()); }
        C->SetSourceLive(true);
        TestTrue(TEXT("Adapter"),C->SetEnd(false,{-100,0,400},true));
        TestTrue(TEXT("Magnet"),C->SetEnd(true,{100,0,400},true));
        TestTrue(TEXT("Charging"),C->IndicatorState==TEXT("Amber"));
        C->SetFullyCharged(true);
        TestTrue(TEXT("Charged"),C->IndicatorState==TEXT("Green"));
        TestFalse(TEXT("Breakaway"),C->SetEnd(true,{101,0,400},true));
        TestTrue(TEXT("Off"),!C->ConnectedB && C->ConnectedA && C->IndicatorState==TEXT("Off"));
        C->Destroy();
        return true;
    }
    return false;
}
#endif
