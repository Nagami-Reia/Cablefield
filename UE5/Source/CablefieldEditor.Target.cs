using UnrealBuildTool;
public class CablefieldEditorTarget : TargetRules {
    public CablefieldEditorTarget(TargetInfo target) : base(target) {
        Type = TargetType.Editor;
        DefaultBuildSettings = BuildSettingsVersion.V7;
        IncludeOrderVersion = EngineIncludeOrderVersion.Unreal5_8;
        ExtraModuleNames.Add("Cablefield");
    }
}
