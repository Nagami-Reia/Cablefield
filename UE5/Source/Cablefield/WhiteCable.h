#pragma once
#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "WhiteCable.generated.h"

UCLASS(Blueprintable)
class CABLEFIELD_API AWhiteCable : public AActor
{
    GENERATED_BODY()
public:
    AWhiteCable();
    virtual void OnConstruction(const FTransform& Transform) override;
    UPROPERTY(EditAnywhere,BlueprintReadOnly,Category="Cable",meta=(MakeEditWidget=true))
    FVector TipA=FVector(-50,0,0);
    UPROPERTY(EditAnywhere,BlueprintReadOnly,Category="Cable",meta=(MakeEditWidget=true))
    FVector TipB=FVector(50,0,0);
    UPROPERTY(BlueprintReadOnly,Category="Cable") bool ConnectedA=false;
    UPROPERTY(BlueprintReadOnly,Category="Cable") bool ConnectedB=false;
    UPROPERTY(BlueprintReadOnly,Category="Cable") bool SourceLive=false;
    UFUNCTION(BlueprintCallable,Category="Cable") bool SetEnd(bool EndB,FVector WorldTip,bool Plugged);
    UFUNCTION(BlueprintCallable,Category="Cable") void SetSourceLive(bool Live);
    UFUNCTION(BlueprintPure,Category="Cable") bool IsPowered() const { return ConnectedA && ConnectedB && SourceLive; }
    UFUNCTION(BlueprintImplementableEvent,Category="Cable") void PowerChanged(bool Powered);
protected:
    UPROPERTY() TObjectPtr<class UBoxComponent> GrabEndB;
    double Reach=100,HeadB=2.34;
    virtual void RefreshIndicator() {}
    UPROPERTY() TArray<TObjectPtr<class USplineMeshComponent>> Sections;
    UPROPERTY() TArray<TObjectPtr<class UStaticMeshComponent>> Plugs;
    void Layout();
};

UCLASS(Blueprintable)
class CABLEFIELD_API AMagSafe3Cable : public AWhiteCable
{
    GENERATED_BODY()
public:
    AMagSafe3Cable();
    UFUNCTION(BlueprintCallable,Category="Cable") void SetFullyCharged(bool Full);
    UPROPERTY(BlueprintReadOnly,Category="Cable") bool FullyCharged=false;
    UPROPERTY(BlueprintReadOnly,Category="Cable") FName IndicatorState=TEXT("Off");
protected:
    virtual void RefreshIndicator() override;
    UPROPERTY() TObjectPtr<UMaterialInterface> OffMaterial;
    UPROPERTY() TObjectPtr<UMaterialInterface> ChargingMaterial;
    UPROPERTY() TObjectPtr<UMaterialInterface> FullMaterial;
};
