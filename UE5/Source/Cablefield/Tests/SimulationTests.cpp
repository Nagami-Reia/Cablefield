#include "../Contracts.h"
#include "Misc/AutomationTest.h"
#include "JsonObjectConverter.h"
#if WITH_DEV_AUTOMATION_TESTS
using namespace CF;
#define CF_TEST(Name) IMPLEMENT_SIMPLE_AUTOMATION_TEST(FCF##Name,"Cablefield." #Name,EAutomationTestFlags_ApplicationContextMask | EAutomationTestFlags::EngineFilter) \
bool FCF##Name::RunTest(const FString& Parameters)
CF_TEST(ClockAndData)
{
    Simulation A,B;
    for(int32 I=0;I<4;++I) {
        if(!TestTrue(TEXT("Course loads"),A.Start(I))) return false;
        A.Advance(2.1);
        TestTrue(TEXT("Start"),A.State().Stage()==EClassPhase::Active);
        A.Submit(EOperation::Hide);
        A.Advance(A.Rules().Duration);
        TestEqual(TEXT("Survival"),A.State().Outcome,FString(TEXT("SURVIVAL")));
        TestEqual(TEXT("Reward"),A.State().Cash,60+A.Rules().Reward);
        A.Advance(.1);
        TestTrue(TEXT("Completed"),A.State().Stage()==EClassPhase::Completed);
    }
    TestFalse(TEXT("Reject unknown course"),A.Start(4));
    A.Start(); B.Start();
    A.Advance(6);
    for(int32 I=0;I<360;++I) B.Advance(1./60);
    TestEqual(TEXT("Frame independent"),A.Save(),B.Save());
    TestTrue(TEXT("Teacher patrol"),A.State().Teacher!=A.Rules().Route[0]);
    return true;
}
CF_TEST(Power)
{
    Simulation A;
    if(!A.Start()) return false;
    A.Advance(2.1);
    double Initial=A.State().LaptopBattery;
    for(auto Op:{EOperation::Wall,EOperation::Strip,EOperation::Wall}) {
        A.Submit(Op); A.Advance(.05);
        TestFalse(TEXT("Open circuit"),A.State().Power());
    }
    TestTrue(TEXT("Battery drains"),A.State().LaptopBattery<Initial);
    A.Submit(EOperation::Strip); A.Advance(.25);
    TestTrue(TEXT("Power restored"),A.State().Power());
    TestTrue(TEXT("Charging"),A.State().LaptopBattery>Initial);
    auto Line=A.Cable(); Line.Strip.Pos={-3,0};
    TestFalse(TEXT("Overlength"),Line.Valid());
    A.Start(1); A.Advance(2.2);
    TestTrue(TEXT("Trips"),A.State().Tripped);
    A.Submit(EOperation::Hide); A.Advance(5);
    A.Submit(EOperation::Reset); A.Advance(.05);
    TestFalse(TEXT("Reset"),A.State().Tripped);
    return true;
}
CF_TEST(Replay)
{
    Simulation A,B;
    if(!A.Start()) return false;
    A.Advance(2.1);
    A.Submit(EOperation::Switch); A.Submit(EOperation::Move,{1,0}); A.Advance(.2);
    A.Submit(EOperation::Up);
    TestTrue(TEXT("Player moved"),A.State().Player.X>0);
    TestFalse(TEXT("Other player denied"),A.Submit(EOperation::Attack,{},2).Accepted);
    TestTrue(TEXT("Private observation"),A.Observe(2).Battery<0);
    if (!TestTrue(TEXT("Restore"),B.Restore(A.Save()))) return false;
    A.Advance(1); B.Advance(1);
    TestEqual(TEXT("Replay queue and RNG"),A.Save(),B.Save());
    auto Head=A.State().Snake.Body[0];
    A.Submit(EOperation::Pause); A.Advance(.5);
    TestTrue(TEXT("Paused"),A.State().Snake.Body[0]==Head);
    TestFalse(TEXT("Invalid snapshot"),B.Restore(TEXT("{}")));
    return true;
}
CF_TEST(Combat)
{
    Simulation A;
    if(!A.Start()) return false;
    A.Advance(2.1);
    auto Attack=A.Submit(EOperation::Attack);
    A.Advance(.05);
    TestEqual(TEXT("Damage"),A.State().HP,62.);
    TestEqual(TEXT("Causality"),A.State().Events.Last().Cause,Attack.Sequence);
    A.Submit(EOperation::Attack); A.Advance(.05);
    TestEqual(TEXT("Energy guard"),A.State().HP,62.);
    auto Fixture=A.State();
    Fixture.HP=38; Fixture.Energy=40;
    FString Json;
    FJsonObjectConverter::UStructToJsonObjectString(Fixture,Json);
    if(!TestTrue(TEXT("Load combat fixture"),A.Restore(Json))) return false;
    A.Submit(EOperation::Attack); A.Advance(.05);
    TestEqual(TEXT("Elimination"),A.State().Outcome,FString(TEXT("ELIMINATION")));
    A.Submit(EOperation::Restart); A.Advance(.05);
    TestEqual(TEXT("Reset"),A.State().HP,100.);
    return true;
}
CF_TEST(Contracts)
{
    Simulation A;
    if(!A.Start()) return false;
    A.Advance(2.1);
    auto Before=A.Save();
    auto D=DeviceDefinition::Read(DeviceCategory::Laptop);
    TestTrue(TEXT("Dimensioned chassis"),D.BodyCm.GetMin()>0);
    TestTrue(TEXT("Phone profile"),DeviceDefinition::Read(DeviceCategory::Phone).BodyCm.Y<D.BodyCm.Y);
    D.Mesh=TEXT("/Engine/BasicShapes/Cylinder.Cylinder");
    D.BodyCm.Y+=1;
    TestEqual(TEXT("Visual changes isolated"),A.Save(),Before);
    A.Submit(EOperation::Switch); A.Advance(.05);
    TestTrue(TEXT("SDK load"),Views::Device(A.State(),true).Performance.Load>0);
    A.Submit(EOperation::Hide); A.Advance(.05);
    TestEqual(TEXT("Hidden load"),Views::Device(A.State(),true).Performance.Load,0.);
    TestTrue(TEXT("Network sample"),Views::Network(A.State()).LatencyMs>0);
    return true;
}
CF_TEST(Inspection)
{
    Simulation A;
    if(!A.Start()) return false;
    A.Advance(2.1);
    auto Fixture=A.State();
    Fixture.Player=Fixture.Teacher+FVector2D(0,1);
    Fixture.Suspicion=99;
    FString Json;
    FJsonObjectConverter::UStructToJsonObjectString(Fixture,Json);
    if(!A.Restore(Json)) return false;
    A.Occluded=[](FVector2D,FVector2D){return true;};
    A.Advance(.05);
    TestFalse(TEXT("Occluded"),A.State().Seeing);
    A.Occluded=nullptr;
    if(!A.Restore(Json)) return false;
    A.Advance(.05);
    TestEqual(TEXT("Violation ends round"),A.State().Outcome,FString(TEXT("CAUGHT")));
    TestEqual(TEXT("No reward"),A.State().Cash,60);
    return true;
}
#undef CF_TEST
#endif
