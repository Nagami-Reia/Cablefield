"""Remove machine-specific Interchange and FBX import metadata before distribution."""
import unreal as u

for group, names in [('WhiteCable', ['Jacket','Plug','Weave_N']), ('MagSafe3',['Jacket','MagHead'])]:
    for name in names:
        path=f'/Game/Cablefield/Infrastructure/{group}/{name}'
        asset=u.load_asset(path)
        assert asset
        if name=='Weave_N':
            u.RoundsMode.clear_cable_texture_source()
        else:
            asset.set_editor_property('asset_import_data', u.AssetImportData(outer=asset))
        assert u.EditorAssetLibrary.save_loaded_asset(asset, only_if_is_dirty=False)
        u.log('CF_CLEAN '+path)
