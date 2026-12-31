#include "Contracts.h"
namespace CF {
DeviceDefinition DeviceDefinition::Read(DeviceCategory Kind)
{
    DeviceDefinition Def;
    Def.Category=Kind;
    const TCHAR* Sections[]={TEXT("Cablefield.Laptop"),TEXT("Cablefield.Desktop"),TEXT("Cablefield.Tablet"),TEXT("Cablefield.Phone")};
    const TCHAR* Section=Sections[int(Kind)];
    auto ReadNumber=[&](const TCHAR* Key,double& Value,double Min,double Max){
        float V;
        if(GConfig->GetFloat(Section,Key,V,GGameIni) && FMath::IsFinite(V)) Value=FMath::Clamp(double(V),Min,Max);
    };
    ReadNumber(TEXT("WidthCm"),Def.BodyCm.Y,4,60);
    ReadNumber(TEXT("DepthCm"),Def.BodyCm.X,6,40);
    ReadNumber(TEXT("ThicknessCm"),Def.BodyCm.Z,.4,60);
    ReadNumber(TEXT("Aspect"),Def.Aspect,.4,2.4);
    ReadNumber(TEXT("OpenDegrees"),Def.OpenDegrees,90,135);
    Def.ConnectorCm={0,-Def.BodyCm.Y/2,Def.BodyCm.Z/2};
    GConfig->GetVector(Section,TEXT("ConnectorCm"),Def.ConnectorCm,GGameIni);
    GConfig->GetString(Section,TEXT("Material"),Def.Material,GGameIni);
    GConfig->GetString(Section,TEXT("Mesh"),Def.Mesh,GGameIni);
    return Def;
}
}
