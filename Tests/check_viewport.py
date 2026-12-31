"""Exercise the same inline geometry used by UIKit and check preference wiring."""
import subprocess, tempfile, pathlib
root=pathlib.Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as td:
    exe=pathlib.Path(td)/'check'
    subprocess.run(['cc','-std=c11','-Wall','-Werror','-I',str(root/'Plus/Core'),'-x','c','-','-lm','-o',str(exe)],
                   input=r'''
#include "K37LayoutMetrics.h"
#include <assert.h>
int main(void) {
    // Source Story screenshot scaled from 591 px to 414 points.
    double scale=414./591., left=73*scale, right=421*scale, red=431*scale;
    double dia=K37GemSize(right-left,55*scale);
    assert(dia>0 && right-dia-6-left>=100 && right<red);
    assert(K37ReplyScore(55*scale,55*scale,red-right,0,1)>=0);
    assert(K37ReplyScore(38,38,6,11,1)<0);
    assert(K37ReplyScore(38,38,38,0,1)<0);
    assert(K37ReplyScore(38,38,-10,0,1)<0);
    assert(K37GemSize(120,38)==0);
    assert(K37BlueComponents(24./255,119./255,242./255,1));
    assert(K37BlueComponents(0,122./255,1,1));
    assert(K37BlueComponents(8./255,102./255,1,.2));
    assert(!K37BlueComponents(1,.16,.25,1));
    assert(!K37BlueComponents(.9,.9,.9,1));
    assert(!K37BlueComponents(.1,.45,1,.01));
    assert(K37RailPair(38,38,46,0));
    assert(K37RailPair(24,32,40,-3));
    assert(!K37RailPair(38,38,10,0));
    assert(!K37RailPair(38,38,46,15));
    assert(!K37RailPair(18,50,48,0));
    for (int w=260;w<=1280;w++) {
        double h=K37BannerHeight(w);
        assert(h>=94 && h<=126);
        assert(h+7 < h+17);
    }
    for (int w=175;w<=420;w++)
        for (int h=25;h<60;h++) {
            double gem=K37GemSize(w,h);
            assert(gem>=30 && gem<=42 && w-gem-6>=100);
        }
    return 0;
}
''',text=True,check=True)
    subprocess.run([exe],check=True)
def get(name):
    return next(root.rglob(name)).read_text('utf8')
ui=get('FK3VNSettingsViewController.mm')
menu=ui.split('self.menuGroups = @[',1)[1].split('];',1)[0]
assert menu.index('section_app')<menu.index('section_profile')
assert ui.index('row(@"k_wall"')<ui.index('row(@"k_wall_visible"')<ui.index('toggle(@"k_theme_buttons"')
editor=get('K37WallpaperController.m')
assert 'self.visibility' not in editor and 'k_wall_visible' not in editor
assert editor.index('button:@"restore_one"') < editor.index('title:@"k_wall_blur"')
home=get('K37HomeView.m')
assert 'self.shade.frame=self.bounds' in home and 'K37FixedBackdrop' in home and ')*2,560' not in home
assert 'UIAccessibilityReduceMotionStatusDidChangeNotification' in home and 'CAEmitterLayer' in home
assert home.count('K37BannerHeight(w)')==2
assert 'K37WallpaperReady' in home and 'K37WallpaperReady' in editor
story=get('K37Gallery.m')
assert 'constant:-106' not in story and 'K37ReplyScore' in story and 'K37GemSize' in story
assert 'UIKeyboardWillShowNotification' in story and 'k_plus_warning' in story
assert 'storyPreviewAcknowledged' in story and 'UIAlertActionStyleCancel' in story
assert 'FBSnacksSuperReactionFeatureAccessController' not in story
assert 'K37RailPair' in story and 'K37EndStoryHeart' in story
assert 'sw.onTintColor=K37Accent(NO)' in story and 'UIColor.systemOrangeColor' in story
assert 'k37SessionPreview' not in story
assert 'k_plus_warning' in story and 'k37Consented' in story
assert 'K37StorySummary()' in get('FK19Services.m')
hdr=get('FBPHDRHooks.xm')
assert 'K37WindowRange(window,active)' in hdr and 'K37PlayerBinding' in hdr
assert 'if (before!=FBPHDRDisabled()) K37RecheckHDR()' in hdr
assert 'K37RestoreLayer' in hdr and 'K37LimitDisplay' in hdr and 'K37LimitStrength' in hdr
assert 'hdrRendering' in get('FK19Services.m')
print('PASS story and banner geometry, menus, animation, viewport, consent and HDR refresh wiring')
