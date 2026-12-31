#pragma once
#include "Simulation.h"

namespace CF {
enum class DeviceCategory : uint8 { Laptop, Desktop, Tablet, Phone };
enum class DevicePowerState : uint8 { Off, Battery, External };
struct DeviceBatteryState { double Percent; };
struct DevicePerformanceProfile { double Scale; double Load; };
struct DeviceDefinition {
    DeviceCategory Category=DeviceCategory::Laptop;
    FVector BodyCm={24,35,2};
    double Aspect=1.6;
    double OpenDegrees=105;
    FVector ConnectorCm={0,-17.5,1};
    FString Material=TEXT("Slate");
    FString Mesh;
    static DeviceDefinition Read(DeviceCategory Category);
};
struct DeviceInstance {
    FEntityID Id;
    DevicePowerState Power;
    DeviceBatteryState Battery;
    DevicePerformanceProfile Performance;
};
struct NetworkSample {
    double LatencyMs,PacketLoss,JitterMs;
    bool Connected;
    TOptional<double> BandwidthMbps,SignalStrength,Congestion;
};
struct DetectionRecord { int32 Tick; FEntityID Teacher,Player; double Suspicion; };
struct AuthorityProfile { bool Inspect=true,Unplug=false,Confiscate=false; };
struct RuleDefinition { FString Id=TEXT("device_visible"); double Threshold=100; };
struct PenaltyDefinition { FString Outcome=TEXT("CAUGHT"); bool EndRound=true; };
struct ConfiscationState { FEntityID Device; int32 ReturnDay; };
struct Progression {
    TArray<FEntityID> Inventory;
    TMap<FEntityID,double> Battery,TeacherMemory;
    TMap<FEntityID,FString> CharacterStatus;
    TArray<DetectionRecord> Discipline;
    TArray<ConfiscationState> Confiscated;
    TArray<FString> Schedule;
    int32 Cash=60;
};
using PersistentPenaltyInterface=TFunction<void(const DetectionRecord&,const PenaltyDefinition&)>;
using DeviceScreenInterface=TFunction<void(const DeviceInstance&,const FCFSnake&)>;
using DeviceInteractionInterface=TFunction<ActionResult(EOperation,FEntityID)>;
using TransportInterface=TFunction<void(const ActionRequest&)>;
using DamageResolver=TFunction<StateMutation(double,int32)>;
using HitFeedback=TFunction<void(const StateMutation&)>;
struct Views {
    static DeviceInstance Device(const SimulationState& S,bool Phone) {
        double Battery=Phone?S.PhoneBattery:S.LaptopBattery;
        auto P=S.Power()?DevicePowerState::External:Battery>.1?DevicePowerState::Battery:DevicePowerState::Off;
        const double Load=Phone && S.Phone && !S.Hidden && P!=DevicePowerState::Off?S.Snake.Load():0;
        return {Phone?6:5,P,{Battery},{Phone?1.:S.Performance,Load}};
    }
    static NetworkSample Network(const SimulationState& S) {
        return {S.Ping,S.Loss,S.Jitter,!S.Offline,{},{},{}};
    }
};
}
