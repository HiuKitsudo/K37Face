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
assert len(groups)==16 and set(groups)==set(registry)
assert sections.index('fk_quit')>sections.index('fk_about')>sections.index('k_telegram')>sections.rindex('section_')
visible=[]
for group in groups:
    options=ui.split('*'+registry[group]+' = @[',1)[1].split('\n    ];',1)[0]
    keys=re.findall(r'(?:row|toggle)\(@"(\w+)"',options)
    assert keys and len(keys)==len(set(keys))
    for key in keys:
        assert f'@"{key}": @"{group}"' in utils,(key,group)
    assert f'@"{group}": [UIColor colorWithRed:' in utils,group
    visible +=keys
assert len(visible)==len(set(visible))==141
assert "k_wall" in visible and '@"k_wall": @"section_app"' in utils
tiles=set(re.findall(r'@"(\w+)": @"[^"]+"',utils.split("specs = @{")[1].split("};")[0]))
required=set(visible+groups+['k_version','k_facebook','k_ios','k_device']+['k_telegram','fk_about','fk_quit']+re.findall(r'@"key":@"(\w+)"',about))
assert tiles==required,(tiles-required,required-tiles)
assert 'rightBarButtonItems' not in ui and 'info.circle' not in ui
assert '[self quitImmediately]' in ui and 'askToQuit' not in ui
assert 'fk_quit_question' not in ui and 'fk_quit_busy' not in ui and 'quit_confirm' not in ui
press=next(root.rglob('FK3VNMenu.xm')).read_text('utf8')
assert 'gesture.delegate=FBPSettingsTarget.shared;' in press and 'gesture.cancelsTouchesInView = NO' in press
assert 'shouldRequireFailureOfGestureRecognizer:' in press and 'shouldBeRequiredToFailByGestureRecognizer:' in press
assert 'K37CompetingPress(ours,other)==K37PressPlusFirst' in press.split('shouldRequireFailureOfGestureRecognizer:')[1].split('}')[0]
assert 'K37CompetingPress(ours,other)==K37PressMenuFirst' in press.split('shouldBeRequiredToFailByGestureRecognizer:')[1].split('}')[0]
assert 'K37GestureFromLEM(cls)' in press and 'strcmp(path,other)==0' in press
assert 'FBPAttachSettingsGesture(target,logo);' in press and 'K37AttachedMenu(attached)' in press
assert 'removeGestureRecognizer:' not in press and 'requireGestureRecognizerToFail:' not in press
assert 'press.numberOfTouchesRequired==1' in press and 'press.numberOfTapsRequired==0' in press
assert ui.count("FK3VNCloseFacebook(")==1 and 'exit(' not in ui
assert 'FBP_VERSION' in utils and 'CFBundleShortVersionString' in utils and 'device.systemVersion' in utils
assert '@"iPhone15,2": @"iPhone 14 Pro"' in utils and 'NSURLSession' not in utils
assert 'S. SHAJON' in about and '@anhblue1102' in about and 'Kitsudo' in about
assert 'FK3VNInstallOLED();' in read('Plus/Core/FK3VNEntry.mm')
assert 'FBPEnabled(FBPKeyOLED)' in read('Plus/Features/OLED/FBPOLEDHooks.xm')
assert 'FBPEnabled(FBPKeyOLEDDividers)' in read('Plus/Features/OLED/FBPOLEDHooks.xm')
assert 'LEMSeasonButtonsTick(' in read('Plus/Features/OLED/FBPOLEDHooks.xm')
for p in (root/'layout/Library/Application Support/FK3VN.bundle').rglob('Localizable.strings'):
    values={k:json.loads(v) for k,v in re.findall(r'^"(\w+)" = (".*");$',p.read_text('utf8'),re.M)}
    for key in groups+visible+['k_telegram','fk_about','fk_quit']:
        assert values[key+'_desc'].strip(),(p,key)
    for key in set(groups+visible+['fk_done','fk_about','fk_quit']) | set(re.findall(r'FK3VNL\(@"(\w+)"\)',ui+about)):
        assert values[key],(p,key)
print(f'{len(groups)} menus, {len(visible)} features, {len(tiles)} icon mappings. Credits, quit action, device information card and OLED checks passed.')

assert "if (FBPEnabled(FBPKeyLemSeasonButtons)) sw.onTintColor=K37Accent(NO)" in ui and "sw.thumbTintColor" not in ui
assert 'UIColor *fill = FK3VNGroupTint(key);' in utils
assert 'sw.tintColor' not in ui and 'sw.transform' not in ui
assert not re.search(r'row\(@"\w+", YES,',ui)
assert 'FK19SweepCache(' in ui and 'FK3VNCheckNow(' in ui and 'FK19Report(' in ui
assert '[FK3VNPrefs.shared resetToDefaults]' in ui and '[FBPPrefs.shared resetToDefaults]' in ui
assert 'resetStandardUserDefaults' not in ui and 'removePersistentDomainForName' not in ui

for key in ('n_tick','n_namehex','n_logohex','n_texthex','n_badgehex'):
    assert key in visible and '@"'+key+'":FBPKey' in ui
assert '[self pickColor:key]' in ui and '[self restoreItem:key]' in ui
assert 'removeOverrideForKey:mode' in ui and 'removeOverrideForKey:pref' in ui
home = read('Plus/Core/K37HomeView.m')
assert '_brand.text=@"K37Face"' in home and 'UIFontWeightHeavy' in home and 'K37Emblem(' in home and 'FBP_VERSION' in utils
assert 'self.focusIndex' in ui and 'scrollToRowAtIndexPath:index' in ui
assert 'NSDiacriticInsensitiveSearch' in home and 'stringByReplacingOccurrencesOfString:@"đ"' in home
assert 'row.setter(sender.isOn)' in ui and 'row.getter()' in ui
assert {'download_story', 'block_ads', 'anonymous_stories', 'fk_oled'} <= set(visible)
assert 'UISwitch' not in home and 'quickTitle' not in home and 'quickAction' not in ui
assert 'return CGRectGetMaxY(self.strip.frame);' in home
assert 'self.strip.hidden=self.themeTitle.hidden=collapsed;' in home
assert 'self.home.search' in ui and 'themeChanged' in home
assert 'fk_community' not in about and 'fk_sources' not in about
for key in ('fk_license','fk_notices','fk_lem','fk_plus'):
    assert key in about
assert 'k_notify' in visible
print('Verified compact header, original controls, search navigation, branding and credits.')

# Section boundaries must not change a flat search hit or the switch it controls.
anchors=dict(re.findall(r'@"(\w+)":@"(h_\w+|k_title)"',ui))
info=['k_version','k_facebook','k_ios','k_device']
assert sections.index('fk_about')<sections.index('k_version')<sections.index('k_device')<sections.index('fk_quit')
assert 'FK3VNVersionFooter' not in ui+utils and 'device.name' not in utils
assert 'self.rows[indexPath.row]' not in ui and 'sw.tag = [self flatIndex:indexPath]' in ui
assert 'pathForIndex:self.focusIndex.integerValue' in ui
assert 'self.starts[path.section].integerValue+path.row' in ui
assert 'index-self.starts[s].integerValue' in ui
assert 'k_fblang' not in visible and 'k_theme_buttons' in visible
assert not set(anchors)-set(visible)
for group in groups:
    block=ui.split('*'+registry[group]+' = @[',1)[1].split('\n    ];',1)[0]
    items=re.findall(r'(?:row|toggle)\(@"(\w+)"',block)
    offsets=[i for i,key in enumerate(items) if not i or key in anchors]+[len(items)]
    if group=='section_profile':
        assert offsets==[0,4,7,12,16,22],offsets
        assert items[7:12]==['k_title','k_plate','k_titlefont','k_titlemode','k_titleshine']
        assert items[16]=='k_advanced'
    for i,key in enumerate(items):
        sec=next(s for s,end in enumerate(offsets[1:]) if i<end)
        relative=i-offsets[sec]
        assert 0<=relative<offsets[sec+1]-offsets[sec] and items[offsets[sec]+relative]==key
assert '_mark.text=' not in home and '_logo.text=' not in home
assert 'banner.mark.image=FK3VNMenuIcon(iconKey)' in home and 'self.logo.image=K37Emblem(' in home
picker=ui.split('@implementation K37LanguageController')[1].split('@end')[0]
assert 'UITableViewCellAccessoryCheckmark' in picker and 'UIAlert' not in picker and 'message:' not in picker
assert 'NSBundle.mainBundle.localizations' in picker and 'FK3VNAvailableLanguageCodes()' in picker
assert 'K37SetAppLanguage(code)' in picker and 'K37ResetUILanguage();' in ui
assert 'k_theme_buttons' in ui and 'FBPKeyLemSeasonButtons:@YES' not in read('Plus/Core/FBPPrefs.m')
buttons=read('Plus/Features/Season/K37ThemeButtons.xm')
for term in ('lemUndress(', 'FBPSettingsDidChangeNotification', 'self.userInteractionEnabled = NO',
             'K37Accent(', 'K37ThemeControlsEnabled()', 'cell-ufi-', 'feed-inline-composer-button',
             'LEMSeasonButtonsTick', 'LEMSeasonButtonsRepaint', 'lemDressProfile', 'lemDressPosts',
             'lemDressComposers', 'lemDressBar', 'lemUndressBar', 'lemTapped', 'lemMateOf', 'K37ThemeTab',
             'setIconColor:', 'setUseAccentSelectionColor:', 'K37RepaintActions', 'k37Touched'):
    assert term in buttons,term
assert 'K37ThemeTab((UIView *)self)' in next(root.rglob('FK3VNMenu.xm')).read_text('utf8')
words=next(root.rglob('LEMTextColor.xm')).read_text('utf8')
assert 'K37IsFacebookBlue' in words and 'K37ControlInk' in words and 'FBPNameColor' in words
preferences=read('Plus/Features/Season/LEMSeason.m')
assert 'K37LoadControls' in preferences and 'controlsEnabled=FBPEnabled(FBPKeyLemSeasonButtons)' in preferences
assert 'K37PaintTabItems' in buttons and 'scrollEdgeAppearance' in buttons
for path in (root/'layout/Library/Application Support/FK3VN.bundle').glob('*.lproj/Localizable.strings'):
    keys=set(re.findall(r'^"(\w+)" = ',path.read_text('utf8'),re.M))
    assert set(info+list(anchors.values()))<=keys
print('Section paths, reset, headers, language picker, version card and optional button colors checked.')

assert 'fk3vn.restore.' not in ui and 'decorateAction:' not in ui
editor=ui.split('- (void)editInput:')[1].split('- (void)confirmClearCache')[0]
assert editor.index('[alert addAction:save]')<editor.index('[self addRestoreTo:alert')<editor.index('FK3VNL(@"cancel")')
assert 'count ? nil' in editor and 'fk_count_hint' not in editor
assert 'UIColor.secondaryLabelColor' in ui.split('@implementation K37ValueCell')[1].split('@end')[0]
assert 'UIFontWeightMedium' not in ui.split('@implementation K37ValueCell')[1].split('@end')[0]
assert 'k37.profileAdvanced' in ui and 'limit=advanced+1' in ui and 'self.revealAdvanced=YES' in ui
assert 'k37.globalTheme' in home and 'k37.globalTheme' in read('Plus/Core/FK3VNEntry.mm')
assert 'K37Wallpaper()' in read('Plus/Features/Season/LEMSeason.m')
assert 'K37FBMark' in utils and 'K37PlusMark' in utils
import base64
marks=re.findall(r'K37(?:FB|Plus)Mark=([^;]+);',read('K37Brand.inc'))
assert len(marks)==2
for src,image in zip(marks,('facebook','logo')):
    data=base64.b64decode(''.join(re.findall(r'"([^"]+)"',src)),validate=True)
    assert data==(root/'layout/Library/Application Support/FK3VNPlus.bundle'/(image+'.png')).read_bytes()
print('Profile editor, advanced disclosure, brand marks and theme integration checked.')
