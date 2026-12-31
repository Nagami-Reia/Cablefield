#pragma once
#include "CoreMinimal.h"
#include "GameFramework/HUD.h"
#include "GameFramework/GameModeBase.h"
#include "Rounds.generated.h"

UCLASS()
class ACablefieldMode : public AGameModeBase
{
    GENERATED_BODY()
public:
    ACablefieldMode();
};

UCLASS()
class ARoundsHUD : public AHUD
{
    GENERATED_BODY()
    UPROPERTY() TObjectPtr<UTexture2D> Frame;
    class FSocket* Peer = nullptr;
    TArray<uint8> Bytes;
    int32 Received = 0;
    FString Pending;
    int32 Shot = 0;
    double LastFrame = 0;
    double Started = 0;
    FVector2D Last = FVector2D(-1,-1);
public:
    virtual void EndPlay(const EEndPlayReason::Type Reason) override;
    virtual void DrawHUD() override;
};
