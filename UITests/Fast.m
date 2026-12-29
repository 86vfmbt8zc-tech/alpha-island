#import "Fast.h"
#import <UIKit/UIKit.h>

@interface NSObject (EventRecord)
- (instancetype)initForTouchAtPoint:(CGPoint)p offset:(double)o;
- (void)liftUpAtOffset:(double)o;
- (instancetype)initWithName:(NSString *)n;
- (void)addPointerEventPath:(id)p;
- (BOOL)synthesizeWithError:(NSError **)e;
@end

BOOL TapFast(NSArray<NSValue *> *points, double gap, double hold) {
    id record = [[NSClassFromString(@"XCSynthesizedEventRecord") alloc] initWithName:@"typing"];
    if (!record) return NO;
    [points enumerateObjectsUsingBlock:^(NSValue *v, NSUInteger i, BOOL *stop) {
        id path = [[NSClassFromString(@"XCPointerEventPath") alloc] initForTouchAtPoint:v.CGPointValue offset:0.1 + i * gap];
        [path liftUpAtOffset:0.1 + i * gap + hold];
        [record addPointerEventPath:path];
    }];
    NSError *e = nil;
    BOOL ok = [record synthesizeWithError:&e];
    if (!ok) NSLog(@"typing failed: %@", e);
    return ok;
}

BOOL HoldAndTap(CGPoint held, CGPoint tapped) {
    id record = [[NSClassFromString(@"XCSynthesizedEventRecord") alloc] initWithName:@"two fingers"];
    if (!record) return NO;
    id one = [[NSClassFromString(@"XCPointerEventPath") alloc] initForTouchAtPoint:held offset:0.1];
    [one liftUpAtOffset:3.4];
    id two = [[NSClassFromString(@"XCPointerEventPath") alloc] initForTouchAtPoint:tapped offset:2.2];
    [two liftUpAtOffset:2.4];
    [record addPointerEventPath:one];
    [record addPointerEventPath:two];
    NSError *e = nil;
    BOOL ok = [record synthesizeWithError:&e];
    if (!ok) NSLog(@"two fingers failed: %@", e);
    return ok;
}
