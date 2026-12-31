// The themes, four seasons and twelve more: which one is on, their pictures, and what falls. On this phone only.

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

#ifdef __cplusplus
extern "C" {
#endif

/// "tetdo", "tetxanh", "tetdao", "sen", "cauvong", "oaihuong", "thienha", "keobong", "hoanghon", "cucquang", "neon", "hoangkim", "xuan", "ha", "thu", "dong".
NSArray<NSString *> *LEMSeasons(void);
/// Reads Settings again. YES: the theme or its shade is another one now.
BOOL LEMSeasonRefresh(void);
/// The season the app is dressed in; nil: the theme is off. Cheap enough for every layout.
NSString *_Nullable LEMSeasonTheme(void);
/// The same, or with the theme off the one of the calendar.
NSString *LEMSeasonNow(void);
/// How much the picture is darkened, 0.05 to 0.8.
CGFloat LEMSeasonShade(void);
/// The solid colour of bars that something scrolls under.
UIColor *LEMSeasonBarColor(void);
/// The colours of a theme: of a filled button, of an edge, of an icon, of words. Three to six.
NSArray<UIColor *> *LEMSeasonFill(NSString *theme);
NSArray<UIColor *> *LEMSeasonEdge(NSString *theme);
UIColor *LEMSeasonTint(NSString *theme);
NSArray<UIColor *> *LEMSeasonFlow(NSString *_Nullable theme);
/// "theme", a colour mode of the pickers, with the theme it stands for right now, so that
/// whoever remembers what it drew sees the change. Any other mode comes back as it is.
NSString *_Nullable LEMModeNow(NSString *_Nullable mode);
/// A picture of resources/season without its ending. nil: there is none.
UIImage *_Nullable LEMSeasonArt(NSString *name);

/// The same made small, its longer side of so many dots. From any thread.
UIImage *_Nullable LEMSeasonThumb(NSString *name, NSInteger dots);

/// The picture of the season as the ground of a page or a bar. It is a layer behind all
/// the view draws; nothing of Facebook's is moved.
BOOL LEMSeasonHasGround(UIView *view);
BOOL LEMSeasonGroundIsBar(UIView *view);
void LEMSeasonLayGround(UIView *view, BOOL bar);
void LEMSeasonFitGround(UIView *view);
/// All of them, after something moved on the screen.
void LEMSeasonFitGrounds(void);
void LEMSeasonDropGround(UIView *view);
void LEMSeasonDropGrounds(void);

/// Petals, bubbles, leaves or snow over a page that was just opened, for a few seconds.
void LEMSeasonFall(UIWindow *_Nullable window);

/// LEMSeasonButtons.xm: buttons and the tab bar in the colours of the theme.
BOOL LEMSeasonIsButton(UIView *view);
void LEMSeasonButtonsSoon(void);
void LEMSeasonButtonsTick(void);
void LEMSeasonButtonsRepaint(void);
void K37ThemeTab(UIView *bar);
void K37RefreshActionView(UIView *view);
BOOL K37ThemeControlsEnabled(void);
UIColor *K37ControlInk(UITraitCollection * _Nullable traits);
BOOL K37IsFacebookBlue(UIColor * _Nullable color, UITraitCollection * _Nullable traits);

#ifdef __cplusplus
}
#endif

NS_ASSUME_NONNULL_END
