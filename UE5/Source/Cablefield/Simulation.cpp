#include "Simulation.h"
#include "JsonObjectConverter.h"

namespace CF {
constexpr double Dt=SimulationClock::Dt;
static bool ReadCourse(int32 Index,Course& Out)
{
    FString Text;
    TSharedPtr<FJsonObject> Root;
    if (!FFileHelper::LoadFileToString(Text,*(FPaths::ProjectContentDir()/TEXT("Cablefield/Data/round.json"))) ||
        !FJsonSerializer::Deserialize(TJsonReaderFactory<>::Create(Text),Root) || !Root) return false;
    int32 V;
    const TArray<TSharedPtr<FJsonValue>> *Items,*Nodes;
    if (!Root->TryGetNumberField(TEXT("version"),V) || V!=1 || !Root->TryGetArrayField(TEXT("items"),Items) || !Items->IsValidIndex(Index)) return false;
    auto R=(*Items)[Index]->AsObject();
    if (!R || !R->TryGetStringField(TEXT("teacher_name"),Out.Name) ||
        !R->TryGetBoolField(TEXT("unplugs_strip"),Out.Unplugs) ||
        !R->TryGetNumberField(TEXT("reward_cash"),Out.Reward) ||
        !R->TryGetArrayField(TEXT("waypoints"),Nodes) || Nodes->Num()<2) return false;
    auto Number=[&](const TCHAR* Key,double& D){ return R->TryGetNumberField(Key,D) && D>=0 && D<10000; };
    if (!Number(TEXT("duration"),Out.Duration) || Out.Duration<1 ||
        !Number(TEXT("breaker_cap_amps"),Out.Cap) || Out.Cap<=0 ||
        !Number(TEXT("teacher_hp"),Out.HP) || Out.HP<=0 ||
        !Number(TEXT("patrol_speed"),Out.Speed) || !Number(TEXT("vision_range"),Out.Range) ||
        !Number(TEXT("vision_half_angle_deg"),Out.HalfDeg) || !Number(TEXT("suspicion_rate"),Out.Rate) ||
        !Number(TEXT("wifi_base_ping"),Out.Ping) || !Number(TEXT("wifi_loss_base"),Out.Loss) ||
        !Number(TEXT("wifi_wave_amp"),Out.Wave)) return false;
    for (auto& N:*Nodes) {
        const TArray<TSharedPtr<FJsonValue>>* Pos;
        double X,Y;
        if (!N->TryGetArray(Pos) || Pos->Num()!=2 || !(*Pos)[0]->TryGetNumber(X) || !(*Pos)[1]->TryGetNumber(Y)) return false;
        Out.Route.Emplace(X,Y);
    }
    return true;
}

bool Simulation::Start(int32 Round,int32 Seed)
{
    Course New;
    if (!ReadCourse(Round,New)) return false;
    C=MoveTemp(New);
    S=SimulationState{};
    S.Round=Round;
    S.GameSeed=Seed;
    S.NetworkSeed=Seed^28;
    S.Teacher=C.Route[0];
    S.HP=C.HP;
    ResetSnake();
    return true;
}
void Simulation::Emit(const TCHAR* What,int32 Cause,double Value)
{
    GameEvent E;
    E.Tick=S.Tick; E.Cause=Cause; E.Kind=What; E.Value=Value;
    if (S.Events.Num()>=64) S.Events.RemoveAt(0);
    S.Events.Add(E);
    Events.Broadcast(E);
}
ActionResult Simulation::Submit(EOperation Op,FVector2D Axis,FEntityID Player)
{
    if (Player!=1 || Op>EOperation::Stop || Axis.ContainsNaN() || S.Queue.Num()>=64) return {false,0};
    auto& A=S.Queue.AddDefaulted_GetRef();
    A.Player=Player; A.Op=uint8(Op); A.Sequence=++S.Serial; A.Axis=Axis.GetSafeNormal();
    return {true,A.Sequence};
}
ObservationState Simulation::Observe(FEntityID Id) const
{
    return {Id,Id==1 ? (S.Phone ? S.PhoneBattery : S.LaptopBattery) : -1,Id==1 && !S.Hidden,S.Tick};
}
FString Simulation::Save() const
{
    FString R;
    FJsonObjectConverter::UStructToJsonObjectString(S,R);
    return R;
}
bool Simulation::Restore(const FString& Json)
{
    SaveState T;
    Course New;
    if (!FJsonObjectConverter::JsonObjectStringToUStruct(Json,&T,0,0,true) ||
        T.Version!=1 || !ReadCourse(T.Round,New) || !New.Route.IsValidIndex(T.Node) ||
        T.Phase>uint8(EClassPhase::Completed) || T.Snake.Body.IsEmpty() || T.Snake.Body.Num()>224 ||
        T.Queue.Num()>64 || T.Events.Num()>64 || T.Remainder<0 || T.Remainder>=Dt ||
        T.Tick<0 || T.Left<0 || T.HP<0 || T.HP>New.HP || T.LaptopBattery<0 || T.LaptopBattery>100 ||
        T.PhoneBattery<0 || T.PhoneBattery>100) return false;
    for (auto& A:T.Queue) if (A.Player!=1 || A.Op>uint8(EOperation::Stop)) return false;
    C=MoveTemp(New); S=MoveTemp(T);
    return true;
}
void Simulation::Advance(double Seconds)
{
    if (C.Route.IsEmpty() || !FMath::IsFinite(Seconds) || Seconds<0) return;
    S.Remainder+=Seconds;
    while (S.Remainder+1e-10>=Dt) {
        S.Remainder=FMath::Max(0.,S.Remainder-Dt);
        if (S.Remainder<1e-10) S.Remainder=0;
        Step();
    }
}
void Simulation::End(const TCHAR* Reason,int32 Cause)
{
    S.Outcome=Reason;
    if (S.Outcome!=TEXT("CAUGHT")) {
        bool Kill=S.HP<=0;
        S.Cash+=C.Reward+(Kill?60:0);
        S.Score+=Kill?500:250;
    }
    S.Phase=uint8(EClassPhase::Settlement);
    Emit(Reason,Cause);
}
void Simulation::Step()
{
    ++S.Tick;
    TArray<ActionRequest> Batch=MoveTemp(S.Queue);
    for (const auto& A:Batch) {
        EOperation Op=EOperation(A.Op);
        if (Op==EOperation::Restart || (Op==EOperation::Next && S.Stage()==EClassPhase::Completed && S.Outcome!=TEXT("CAUGHT"))) {
            const auto Old=S;
            if (Start(S.Round+int32(Op==EOperation::Next))) {
                S.Remainder=Old.Remainder;
                S.Cash=Old.Cash; S.Score=Old.Score; S.Energy=Old.Energy;
                Emit(TEXT("Reset"),A.Sequence);
            } else Emit(TEXT("CampaignComplete"),A.Sequence);
            return;
        }
        if (S.Stage()==EClassPhase::Active) Apply(A);
        else Emit(TEXT("Inactive"),A.Sequence);
    }
    switch(S.Stage()) {
    case EClassPhase::Initializing: S.Left=FMath::RoundToInt(C.Prep/Dt); ++S.Phase; break;
    case EClassPhase::Preparation: if (--S.Left<=0) ++S.Phase; break;
    case EClassPhase::ClassStart: S.Left=FMath::RoundToInt(C.Duration/Dt); ++S.Phase; Emit(TEXT("BellStart")); break;
    case EClassPhase::Active: {
        FVector2D P=S.Player+S.Axis*(2.2*Dt);
        if (FMath::Abs(P.X)<4.15 && FMath::Abs(P.Y)<4.15 && (!Blocked || !Blocked(P))) S.Player=P;
        Devices();
        Patrol();
        if (S.Suspicion>=100) { Emit(TEXT("Violation")); End(TEXT("CAUGHT")); }
        else if (--S.Left==0) { Emit(TEXT("BellEnd")); End(TEXT("SURVIVAL")); }
        else if (S.Phone && !S.Hidden && S.On() && !S.Snake.Paused) Play();
        break;
    }
    case EClassPhase::Settlement: case EClassPhase::Intermission: ++S.Phase; break;
    default: break;
    }
}
void Simulation::Apply(const ActionRequest& A)
{
    auto Op=EOperation(A.Op);
    bool Was=S.Power();
    bool Valid=true;
    switch(Op) {
    case EOperation::Move: S.Axis=A.Axis; break;
    case EOperation::Stop: S.Axis=FVector2D::ZeroVector; break;
    case EOperation::Switch: S.Phone=!S.Phone; break;
    case EOperation::Hide: S.Hidden=!S.Hidden; break;
    case EOperation::Wall: if (!S.Wall && !Cable().Valid()) Valid=false; else S.Wall=!S.Wall; break;
    case EOperation::Strip: if (!S.Strip && !Cable().Valid()) Valid=false; else S.Strip=!S.Strip; break;
    case EOperation::MoveStrip: {
        auto Line=Cable();
        Line.Strip.Pos=S.Player;
        if ((S.Player-S.StripPos).Size()>2 || (S.Wall && S.Strip && !Line.Valid())) Valid=false;
        else S.StripPos=S.Player;
        break;
    }
    case EOperation::Reset: if (S.Tripped && S.ResetCD<=0) S.Tripped=false; else Valid=false; break;
    case EOperation::Boost: if (S.BoostCD<=0) { S.Boost=8; S.BoostCD=12; } else Valid=false; break;
    case EOperation::Attack:
        if (S.Energy<40) { Valid=false; break; }
        S.Energy-=40; S.Score+=114; S.HP=FMath::Max(0.,S.HP-38); S.Stun=1.6;
        S.Suspicion=FMath::Max(0.,S.Suspicion-18); S.Seeing=false;
        Emit(TEXT("Damage"),A.Sequence,38);
        if (S.HP<=0) End(TEXT("ELIMINATION"),A.Sequence);
        return;
    default: {
        if (!S.Phone || !S.On() || S.Hidden) { Valid=false; break; }
        auto& G=S.Snake;
        if (Op==EOperation::Pause) G.Paused=!G.Paused;
        else if (Op>=EOperation::Up && Op<=EOperation::Right && !G.Paused) {
            FIntPoint D[]={{0,-1},{0,1},{-1,0},{1,0}};
            auto Next=D[int(Op)-int(EOperation::Up)];
            if (Next+G.Dir!=FIntPoint::ZeroValue) G.Pending=Next;
            else Valid=false;
        } else Valid=false;
    }}
    if (Was!=S.Power()) Emit(Was?TEXT("PowerLost"):TEXT("PowerOn"),A.Sequence);
    Emit(Valid?TEXT("Applied"):TEXT("Rejected"),A.Sequence,A.Op);
}

}
