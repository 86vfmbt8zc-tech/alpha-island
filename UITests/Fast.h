#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

/// Taps faster than XCUITest can: all in one go, each with its own finger, so that the next may come down before the last is up.
/// `points` are CGPoints on the screen, `gap` the seconds from one touch to the next, `hold` how long each lasts.
BOOL TapFast(NSArray<NSValue *> *points, double gap, double hold);
/// One finger stays on a key while another taps somewhere else.
BOOL HoldAndTap(CGPoint held, CGPoint tapped);
