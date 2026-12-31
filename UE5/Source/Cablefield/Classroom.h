#pragma once
#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "GameFramework/PlayerController.h"
#include "GameFramework/HUD.h"
#include "Blueprint/UserWidget.h"
#include "Simulation.h"
#include "Classroom.generated.h"

UCLASS()
class ACablefieldMode : public AGameModeBase
{
    GENERATED_BODY()
public:
    ACablefieldMode();
};
UCLASS()
class UClassPanel : public UUserWidget
{
    GENERATED_BODY()
public:
    virtual void NativeOnInitialized() override;
    void Update(const FString& Label);
};
UCLASS()
class AClassHUD : public AHUD
{
    GENERATED_BODY()
public:
    virtual void DrawHUD() override;
};
UCLASS()
class AClassController : public APlayerController
{
    GENERATED_BODY()
    UPROPERTY() TObjectPtr<class UInputMappingContext> Context;
    UPROPERTY() TObjectPtr<UClassPanel> Panel;
    UPROPERTY() TObjectPtr<class AStaticMeshActor> Strip;
    UPROPERTY() TObjectPtr<class AStaticMeshActor> Screen;
    UPROPERTY() TArray<TObjectPtr<class AStaticMeshActor>> People;
    UPROPERTY() TObjectPtr<class AStaticMeshActor> CableLine;
    bool Held[4]={};
    FVector2D Axis=FVector2D::ZeroVector;
    void Key(int32 Index);
    void Direction(int32 Index,int32 Sign);
    void Populate();
    void BindKeys();
    void RenderState();
public:
    CF::Simulation Model;
    bool Debug=false;
    virtual void BeginPlay() override;
    virtual void PlayerTick(float DeltaTime) override;
    UFUNCTION(BlueprintPure,Category="Cablefield") float BatteryPercent() const;
    UFUNCTION(BlueprintCallable,Category="Cablefield") void ToggleDevice();
};
