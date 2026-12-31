#include "../Classroom.h"
#include "Engine/Engine.h"
#include "Engine/World.h"
#include "Misc/AutomationTest.h"
#include "NavigationSystem.h"
#include "UnrealClient.h"
#include "InputKeyEventArgs.h"

#include "Tests/AutomationCommon.h"
#if WITH_DEV_AUTOMATION_TESTS
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FCFWorldTest,"Cablefield.World",
    EAutomationTestFlags::ClientContext | EAutomationTestFlags::EngineFilter)
DEFINE_LATENT_AUTOMATION_COMMAND_TWO_PARAMETER(FCFInputCheck, FAutomationTestBase*, Test, double, StartTime);
bool FCFInputCheck::Update()
{
    for (auto& Context:GEngine->GetWorldContexts()) {
        auto* W=Context.World();
        if(!W || !W->IsGameWorld()) continue;
        auto* PC=Cast<AClassController>(W->GetFirstPlayerController());
        if (!PC) continue;
        auto& S=PC->Model.State();
        if (StartTime==0) {
            Test->TestTrue(TEXT("Classroom loaded"),W->GetMapName().Contains(TEXT("Classroom")));
            Test->TestTrue(TEXT("HUD"),IsValid(PC->GetHUD()));
            Test->TestTrue(TEXT("Active"),S.Stage()==EClassPhase::Active);
            auto* Nav=FNavigationSystem::GetCurrent<UNavigationSystemV1>(W);
            FNavLocation Spot;
            Test->TestTrue(TEXT("Walkable aisle"),Nav && Nav->ProjectPointToNavigation(FVector(0,0,10),Spot,FVector(60,60,80)));
            Test->TestTrue(TEXT("Spawn clear"),!PC->Model.Blocked(FVector2D(0,1.47)));
            Test->TestTrue(TEXT("Before movement"),S.Player.Equals(FVector2D(0,1.58)));
            for(FKey K:{EKeys::Tab,EKeys::W,EKeys::C}) PC->InputKey(FInputKeyEventArgs(nullptr,FInputDeviceId::CreateFromInternalId(0),K,IE_Pressed,1,false,FPlatformTime::Cycles64()));
            StartTime=FPlatformTime::Seconds();
            return false;
        }
        if(FPlatformTime::Seconds()-StartTime<.5) return false;
        for(FKey K:{EKeys::Tab,EKeys::W,EKeys::C}) PC->InputKey(FInputKeyEventArgs(nullptr,FInputDeviceId::CreateFromInternalId(0),K,IE_Released,0,false,FPlatformTime::Cycles64()));
        Test->AddInfo(FString::Printf(TEXT("Player %s, axis %s"),*S.Player.ToString(),*S.Axis.ToString()));
        Test->TestTrue(TEXT("Device input"),S.Phone);
        Test->TestTrue(TEXT("Movement input"),S.Player.Y<1.58);
        Test->TestTrue(TEXT("Cable input"),!S.Strip);
        if(FApp::CanEverRender()) FScreenshotRequest::RequestScreenshot(TEXT("Classroom.png"),true,false);
        return true;
    }
    Test->AddError(TEXT("No game controller"));
    return true;
}
bool FCFWorldTest::RunTest(const FString& Parameters)
{
    ADD_LATENT_AUTOMATION_COMMAND(FCFInputCheck(this,0));
    ADD_LATENT_AUTOMATION_COMMAND(FWaitLatentCommand(1.f));
    return true;
}
#endif
