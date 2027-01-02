#pragma once
#include "CoreMinimal.h"
#include "Simulation.generated.h"

using FEntityID = int32;
enum class EClassPhase : uint8 { Initializing, Preparation, ClassStart, Active, Settlement, Intermission, Completed };
enum class EOperation : uint8 { Wall, Strip, Reset, Switch, Hide, Attack, Boost, Up, Down, Left, Right, Pause, MoveStrip, Restart, Next, Move, Stop };

USTRUCT()
struct FCFActionRequest
{
    GENERATED_BODY()
    UPROPERTY() int32 Player=1;
    UPROPERTY() int32 Sequence=0;
    UPROPERTY() uint8 Op=0;
    UPROPERTY() FVector2D Axis=FVector2D::ZeroVector;

};

USTRUCT()
struct FCFGameEvent
{
    GENERATED_BODY()
    UPROPERTY() int32 Tick=0;
    UPROPERTY() int32 Cause=0;
    UPROPERTY() FString Kind;
    UPROPERTY() double Value=0;

};

USTRUCT()
struct FCFSnake
{
    GENERATED_BODY()
    UPROPERTY() TArray<FIntPoint> Body;
    UPROPERTY() FIntPoint Dir=FIntPoint(1,0);
    UPROPERTY() FIntPoint Pending=FIntPoint(1,0);
    UPROPERTY() FIntPoint Food=FIntPoint(9,8);
    UPROPERTY() FIntPoint Bonus=FIntPoint(-1,-1);
    UPROPERTY() int32 Points=0;
    UPROPERTY() int32 Eaten=0;
    UPROPERTY() double BonusTime=0;
    UPROPERTY() double Crash=0;
    UPROPERTY() double Accum=0;
    UPROPERTY() bool Paused=false;
    double Load() const { return Paused || Crash>0 ? 0.0 : 0.25; }
};

USTRUCT()
struct FCFSimulationState
{
    GENERATED_BODY()
    UPROPERTY() int32 Version=1;
    UPROPERTY() int32 Round=0;
    UPROPERTY() int32 Tick=0;
    UPROPERTY() double Remainder=0;
    UPROPERTY() uint8 Phase=0;
    UPROPERTY() int32 Left=0;
    UPROPERTY() int32 Serial=0;
    UPROPERTY() int32 GameSeed=11;
    UPROPERTY() int32 NetworkSeed=23;
    UPROPERTY() int32 Score=0;
    UPROPERTY() int32 Cash=60;
    UPROPERTY() double Energy=50;
    UPROPERTY() FString Outcome;
    UPROPERTY() FVector2D Player=FVector2D(0,1.58);
    UPROPERTY() FVector2D Axis=FVector2D::ZeroVector;
    UPROPERTY() FVector2D Teacher=FVector2D::ZeroVector;
    UPROPERTY() int32 Node=0;
    UPROPERTY() double Yaw=0;
    UPROPERTY() double HP=0;
    UPROPERTY() double Stun=0;
    UPROPERTY() double Suspicion=0;
    UPROPERTY() double UnplugCD=0;
    UPROPERTY() bool Seeing=false;
    UPROPERTY() bool Hidden=false;
    UPROPERTY() bool Phone=false;
    UPROPERTY() bool Wall=true;
    UPROPERTY() bool Strip=true;
    UPROPERTY() bool Tripped=false;
    UPROPERTY() double ResetCD=0;
    UPROPERTY() double Overload=0;
    UPROPERTY() double Amps=3.2;
    UPROPERTY() FVector2D StripPos=FVector2D(1.25,0.65);
    UPROPERTY() double LaptopBattery=88;
    UPROPERTY() double PhoneBattery=92;
    UPROPERTY() double Heat=48;
    UPROPERTY() double Performance=1;
    UPROPERTY() double Ping=0;
    UPROPERTY() double Loss=0;
    UPROPERTY() double Jitter=0;
    UPROPERTY() double Boost=0;
    UPROPERTY() double BoostCD=0;
    UPROPERTY() bool Offline=false;
    UPROPERTY() FCFSnake Snake;
    UPROPERTY() TArray<FCFActionRequest> Queue;
    UPROPERTY() TArray<FCFGameEvent> Events;
    bool Power() const { return Wall && Strip && !Tripped; }
    bool On() const { return Power() || (Phone ? PhoneBattery : LaptopBattery) > .1; }
    EClassPhase Stage() const { return EClassPhase(Phase); }
};

namespace CF {
using SimulationState=FCFSimulationState;
using ActionRequest=FCFActionRequest;
using GameEvent=FCFGameEvent;
using SaveState=FCFSimulationState;
using RandomStream=FRandomStream;
struct SimulationClock { static constexpr double Dt=.05; };
struct SessionClock { static double Seconds(int32 Ticks) { return Ticks*SimulationClock::Dt; } };
struct ActionResult { bool Accepted; int32 Sequence; };
struct ObservationState { FEntityID Owner; double Battery; bool Visible; int32 Tick; };
struct StateMutation { int32 Cause; FString Kind; double Delta; };
using EventDispatcher=TMulticastDelegate<void(const GameEvent&)>;
struct Course {
    FString Name;
    double Duration=0, Cap=0, HP=0, Speed=0, Range=0, HalfDeg=0, Rate=0, Ping=0, Loss=0, Wave=0, Prep=2;
    int32 Reward=0;
    bool Unplugs=false;
    TArray<FVector2D> Route;
};
inline FVector World(FVector2D P,double Zcm=0) { return FVector(-P.Y*100,P.X*100,Zcm); }
struct CableDefinition { double LengthM=4; };
struct Endpoint { FEntityID Id; FVector2D Pos; bool Connected; };
struct CableInstance {
    Endpoint Outlet, Strip;
    CableDefinition Definition;
    double RouteM() const { return (Outlet.Pos-Strip.Pos).Size()+.25; }
    bool Valid() const { return RouteM()<=Definition.LengthM; }
};
class Simulation {
    SimulationState S;
    Course C;
    void Step();
    void Apply(const ActionRequest& A);
    void Emit(const TCHAR* What,int32 Cause=0,double Value=0);
    void End(const TCHAR* Reason,int32 Cause=0);
    void Devices();
    void Patrol();
    void Play();
    void ResetSnake();
    FIntPoint FreeCell();
public:
    EventDispatcher Events;
    TFunction<bool(FVector2D,FVector2D)> Occluded;
    TFunction<bool(FVector2D)> Blocked;
    const SimulationState& State() const { return S; }
    const Course& Rules() const { return C; }
    bool Start(int32 Round=0,int32 Seed=11);
    ActionResult Submit(EOperation Op,FVector2D Axis=FVector2D::ZeroVector,FEntityID Player=1);
    void Advance(double Seconds);
    FString Save() const;
    bool Restore(const FString& Json);
    ObservationState Observe(FEntityID Id) const;
    CableInstance Cable() const { return {{3,{4.32,.65},S.Wall},{4,S.StripPos,S.Strip},{4}}; }
};
}
