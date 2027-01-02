#include "Simulation.h"

namespace CF {
constexpr double SystemStep=SimulationClock::Dt;
void Simulation::Devices()
{
    const double Delta=SystemStep;
    const bool Active=!S.Phone && !S.Hidden && (S.Power() || S.LaptopBattery>.1);
    const bool Was=S.Power();
    S.ResetCD=FMath::Max(0.,S.ResetCD-Delta);
    S.Amps=S.Tripped?0:3.2;
    if (Was) {
        S.Amps+=(Active?5.4:1.4)+(S.LaptopBattery<98.5?3.6:0)+(S.PhoneBattery<98.5?1.8:0)
            +FMath::Clamp((S.Heat-32)/68,0.,1.)*2.1;
    }
    const double Ratio=S.Amps/C.Cap;
    S.Overload=Ratio>1?S.Overload+Delta:FMath::Max(0.,S.Overload-Delta*1.5);
    if (!S.Tripped && (Ratio>=1.08 || S.Overload>=.35)) {
        S.Tripped=true; S.ResetCD=4.5; S.Overload=0;
        Emit(TEXT("Breaker"),0,S.Amps);
        if (Was) Emit(TEXT("PowerLost"));
    }
    S.LaptopBattery=FMath::Clamp(S.LaptopBattery+Delta*(S.Power()?(Active?3.4:6.2):(Active?-3.4:-1.2)),0.,100.);
    S.PhoneBattery=FMath::Clamp(S.PhoneBattery+Delta*(S.Power()?5.8:(S.Phone&&!S.Hidden?-1.35:-.35)),0.,100.);
    S.Heat=FMath::Clamp(S.Heat+Delta*(Active?(2.45+(S.Power()?1.6:0)):-5.4),32.,100.);
    S.Performance=!S.Power() && S.LaptopBattery<=.1?0:(S.Heat>82?.88-.43*(S.Heat-82)/18:1.);
    S.Boost=FMath::Max(0.,S.Boost-Delta);
    S.BoostCD=FMath::Max(0.,S.BoostCD-Delta);
    double T=C.Duration-S.Left*Delta+Delta;
    double Wave=.5+.5*FMath::Sin(T*.65), Harm=.5+.5*FMath::Sin(T*1.9+1.1);
    double Spike=FMath::Fmod(T,13.)>10.6?1.:0., Mult=S.Boost>0?.25:1.;
    S.Ping=FMath::Max(18.,(C.Ping+C.Wave*(Wave+.28*Harm+.55*Spike))*Mult);
    S.Loss=FMath::Clamp((C.Loss*(1+.85*Wave)+Spike*.16)*Mult,0.,.65);
    S.Offline=S.Boost<=0 && S.Loss>=.42 && Spike>.5 && FMath::Sin(T*3.7)>.72;
    RandomStream R(S.NetworkSeed);
    S.Jitter=R.FRand()*S.Loss*S.Ping;
    S.NetworkSeed=R.GetCurrentSeed();
}

void Simulation::Patrol()
{
    const double Delta=SystemStep;
    S.UnplugCD=FMath::Max(0.,S.UnplugCD-Delta);
    if (S.Stun>0) {
        S.Stun=FMath::Max(0.,S.Stun-Delta);
        S.Suspicion=FMath::Max(0.,S.Suspicion-16*Delta);
        S.Seeing=false;
        return;
    }
    if ((C.Route[S.Node]-S.Teacher).Size()<.14) S.Node=(S.Node+1)%C.Route.Num();
    auto D=C.Route[S.Node]-S.Teacher;
    S.Teacher+=D.GetSafeNormal()*FMath::Min(D.Size(),C.Speed*Delta);
    S.Yaw+=FMath::Clamp(FMath::UnwindRadians(FMath::Atan2(D.X,D.Y)-S.Yaw),-Delta*3.8,Delta*3.8);
    auto To=S.Player-S.Teacher;
    double Dot=FVector2D::DotProduct(To.GetSafeNormal(),FVector2D(FMath::Sin(S.Yaw),FMath::Cos(S.Yaw)));
    S.Seeing=!S.Hidden && To.Size()<=C.Range && (To.Size()<.001 || Dot>=FMath::Cos(FMath::DegreesToRadians(C.HalfDeg)))
        && (!Occluded || !Occluded(S.Teacher,S.Player));
    double Rate=S.Hidden?-34.:(S.Seeing?C.Rate*(S.Phone?.4:1.):-12.5);
    S.Suspicion=FMath::Clamp(S.Suspicion+Rate*Delta,0.,100.);
    if (C.Unplugs && S.Strip && S.UnplugCD<=0 && (S.Teacher-S.StripPos).Size()<=1.35) {
        bool Was=S.Power();
        S.Strip=false; S.UnplugCD=8; Emit(TEXT("TeacherUnplug"));
        if (Was) Emit(TEXT("PowerLost"));
    }
}

FIntPoint Simulation::FreeCell()
{
    RandomStream R(S.GameSeed);
    int32 StartAt=R.RandRange(0,223);
    S.GameSeed=R.GetCurrentSeed();
    for (int32 I=0;I<224;++I) {
        int32 K=(StartAt+I)%224;
        FIntPoint P(K%14,K/14);
        if (!S.Snake.Body.Contains(P) && P!=S.Snake.Bonus && P!=S.Snake.Food) return P;
    }
    return {-1,-1};
}
void Simulation::ResetSnake()
{
    S.Snake=FCFSnake{};
    S.Snake.Body={{6,8},{5,8},{4,8}};
    S.Snake.Food=FreeCell();
}
void Simulation::Play()
{
    auto& G=S.Snake;
    if (G.Crash>0) {
        G.Crash-=SystemStep;
        if (G.Crash<=0) ResetSnake();
        return;
    }
    if (G.BonusTime>0 && (G.BonusTime-=SystemStep)<=0) G.Bonus={-1,-1};
    G.Accum+=SystemStep;
    double Interval=FMath::Max(.085,.145-G.Eaten*.004);
    if (G.Accum<Interval) return;
    G.Accum-=Interval;
    G.Dir=G.Pending;
    FIntPoint P=G.Body[0]+G.Dir;
    int32 Hit=G.Body.Find(P);
    if (P.X<0 || P.Y<0 || P.X>=14 || P.Y>=16 || (Hit>=0 && Hit<G.Body.Num()-1)) {
        G.Crash=1.4;
        Emit(TEXT("SnakeCrash"));
        return;
    }
    G.Body.Insert(P,0);
    if (P!=G.Food && P!=G.Bonus) { G.Body.Pop(); return; }
    bool Bonus=P==G.Bonus;
    int32 Points=Bonus?60:25;
    G.Points+=Points; S.Score+=Points; S.Cash+=Bonus?10:4;
    S.Energy=FMath::Min(100.,S.Energy+(Bonus?9.:4.5));
    if (Bonus) G.Bonus={-1,-1};
    else {
        G.Food=FreeCell();
        if (++G.Eaten%3==0) { G.Bonus=FreeCell(); G.BonusTime=7; }
    }
    Emit(TEXT("SnakeScore"),0,Points);
}
}
