"""Validate menu coverage and navigation without UIKit."""
from pathlib import Path
import re, json
root=Path(__file__).resolve().parents[1]
read=lambda path:(root/path).read_text(encoding="utf-8")
ui=read("FK3VNSettingsViewController.mm")
about=read("FK3VNAboutViewController.mm")
utils=read("FK3VNUIUtils.m")
sections=ui.split('self.menuGroups = @[',1)[1].split('];',1)[0]
groups=re.findall(r'@"(section_\w+)"',sections)
registry=dict(re.findall(r'@"(section_\w+)": (\w+)',ui.split('self.rowsByGroup = @{')[1].split('};')[0]))
assert len(groups)==17 and set(groups)==set(registry)
assert sections.index('fk_quit')>sections.index('fk_about')>sections.rindex('section_')
visible=[]
for group in groups:
    options=ui.split('*'+registry[group]+' = @[',1)[1].split('\n    ];',1)[0]
    keys=re.findall(r'(?:row|toggle)\(@"(\w+)"',options)
    assert keys and len(keys)==len(set(keys))
    for key in keys:
        assert f'@"{key}": @"{group}"' in utils,(key,group)
    assert f'@"{group}": [UIColor colorWithRed:' in utils,group
    visible +=keys
assert len(visible)==len(set(visible))==95
tiles=set(re.findall(r'@"(\w+)": @"[^"]+"',utils.split("specs = @{")[1].split("};")[0]))
required=set(visible+groups+['fk_about','fk_quit']+re.findall(r'@"key":@"(\w+)"',about))
assert tiles==required,(tiles-required,required-tiles)
assert 'rightBarButtonItems' not in ui and 'info.circle' not in ui
assert 'FBPDownloadStore.shared.activeCount' in ui and 'UIAlertActionStyleDestructive' in ui
assert ui.count("FK3VNCloseFacebook(")==1 and 'exit(' not in ui
assert 'FBP_VERSION' in utils and 'CFBundleShortVersionString' in utils and 'device.systemVersion' in utils
assert '@"iPhone15,2": @"iPhone 14 Pro"' in utils and 'NSURLSession' not in utils
assert 'S. SHAJON' in about and '@anhblue1102' in about and 'Kitsudo' in about
assert 'FK3VNInstallOLED();' in read('Plus/Core/FK3VNEntry.mm')
assert 'FBPEnabled(FBPKeyOLED)' in read('Plus/Features/OLED/FBPOLEDHooks.xm')
assert 'FBPEnabled(FBPKeyOLEDDividers)' in read('Plus/Features/OLED/FBPOLEDHooks.xm')
assert 'LEMSeasonButtonsTick(' not in read('Plus/Features/OLED/FBPOLEDHooks.xm')
for p in (root/'layout/Library/Application Support/FK3VN.bundle').rglob('Localizable.strings'):
    values={k:json.loads(v) for k,v in re.findall(r'^"(\w+)" = (".*");$',p.read_text('utf8'),re.M)}
    for key in groups+visible+['fk_about','fk_quit']:
        assert values[key+'_desc'].strip(),(p,key)
    for key in set(groups+visible+['fk_done','fk_about','fk_quit']) | set(re.findall(r'FK3VNL\(@"(\w+)"\)',ui+about)):
        assert values[key],(p,key)
print(f'{len(groups)} menus, {len(visible)} features, {len(tiles)} icon mappings. Credits, quit action, version footer and OLED checks passed.')

assert "sw.onTintColor" not in ui and "sw.thumbTintColor" not in ui
assert 'UIColor *fill = FK3VNGroupTint(key);' in utils
assert 'sw.tintColor' not in ui and 'sw.transform' not in ui
assert not re.search(r'row\(@"\w+", YES,',ui)
assert 'FK19SweepCache(' in ui and 'FK3VNCheckNow(' in ui and 'FK19Report(' in ui
assert '[FK3VNPrefs.shared resetToDefaults]' in ui and '[FBPPrefs.shared resetToDefaults]' in ui
assert 'resetStandardUserDefaults' not in ui and 'removePersistentDomainForName' not in ui

for key in ('n_tick','n_namehex','n_logohex','n_texthex','n_badgehex'):
    assert key in visible and '@"'+key+'":FBPKey' in ui
assert '[weakSelf pickColor:key]' in ui and '[weakSelf restoreItem:key]' in ui
assert 'removeOverrideForKey:mode' in ui and 'removeOverrideForKey:pref' in ui
home = read('Plus/Core/K37HomeView.m')
assert '_brand.text=@"K37Face"' in home and 'UIFontWeightHeavy' in home and 'FBP_VERSION' in home
assert 'self.focusIndex' in ui and 'scrollToRowAtIndexPath:index' in ui
assert 'NSDiacriticInsensitiveSearch' in home and 'stringByReplacingOccurrencesOfString:@"đ"' in home
assert 'row.setter(value)' in ui and 'row.getter()' in ui
quick = re.findall(r'@"(\w+)"',home.split('_keys=@[')[1].split('];')[0])
assert len(set(quick)) == len(quick) == 4 and set(quick) <= set(visible)
assert 'fk_community' not in about and 'fk_sources' not in about
for key in ('fk_license','fk_notices','fk_lem','fk_plus'):
    assert key in about
assert 'k_notify' in visible
print('Verified four quick settings, search navigation, branding and credits.')
