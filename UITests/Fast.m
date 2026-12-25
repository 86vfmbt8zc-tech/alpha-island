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
