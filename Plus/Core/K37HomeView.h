#import <UIKit/UIKit.h>

FOUNDATION_EXPORT UIColor *K37Accent(BOOL dark);
FOUNDATION_EXPORT UIColor *K37Panel(BOOL dark);
FOUNDATION_EXPORT void K37PaintBackground(UITableView *table,BOOL dark,BOOL oled);
FOUNDATION_EXPORT NSString *K37Fold(NSString *text);

@interface K37HomeView : UIView <UITextFieldDelegate>
@property(nonatomic,copy) void (^queryChanged)(NSString *);
@property(nonatomic,copy) void (^themeChanged)(void);
@property(nonatomic,copy) void (^onDone)(void);
@property(nonatomic,copy) void (^onLanguage)(UIView *);
@property(nonatomic,readonly) UISearchTextField *search;
- (void)refresh;
- (void)refreshValues;
- (CGFloat)arrange:(CGFloat)width margin:(CGFloat)inset collapsed:(BOOL)collapsed;
@end

FOUNDATION_EXPORT void K37ShowSectionHeader(UITableView *table, NSString *title, NSString *iconKey);

FOUNDATION_EXPORT NSString *K37PaletteName(void);
FOUNDATION_EXPORT UIImage *K37Wallpaper(void);
FOUNDATION_EXPORT UIColor *K37BarTone(void);

FOUNDATION_EXPORT void K37PreviewVisibility(UITableView *table,CGFloat visibility);
FOUNDATION_EXPORT UIImage *K37WelcomeEmblem(void);
