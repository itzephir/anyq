#import <AppKit/AppKit.h>
#import <ApplicationServices/ApplicationServices.h>
#import <libproc.h>

@interface CGVirtualDisplayDescriptor : NSObject
@property unsigned int vendorID, productID, serialNum, serialNumber, maxPixelsWide, maxPixelsHigh;
@property NSString *name;
@property CGSize sizeInMillimeters;
@property CGPoint whitePoint, redPrimary, greenPrimary, bluePrimary;
@property dispatch_queue_t queue;
@end

@interface CGVirtualDisplayMode : NSObject
- (id)initWithWidth:(unsigned int)width height:(unsigned int)height refreshRate:(double)rate;
@end

@interface CGVirtualDisplaySettings : NSObject
@property NSArray *modes;
@property unsigned int hiDPI;
@end

@interface CGVirtualDisplay : NSObject
@property(readonly) unsigned int displayID;
- (id)initWithDescriptor:(CGVirtualDisplayDescriptor *)descriptor;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)settings;
@end

static NSMutableArray *displays;
static NSWindow *fixtureWindow;

static NSArray *windows(pid_t pid) {
    NSArray *all = CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly, kCGNullWindowID));
    NSMutableArray *result = [NSMutableArray array];
    for (NSDictionary *window in all) {
        if ([window[(id)kCGWindowOwnerPID] intValue] != pid) continue;
        NSDictionary *bounds = window[(id)kCGWindowBounds];
        [result addObject:@{ @"handle":window[(id)kCGWindowNumber], @"x":bounds[@"X"], @"y":bounds[@"Y"], @"width":bounds[@"Width"], @"height":bounds[@"Height"], @"layer":window[(id)kCGWindowLayer] }];
    }
    return result;
}

static id attribute(AXUIElementRef element, CFStringRef name) {
    CFTypeRef value = NULL;
    AXUIElementCopyAttributeValue(element, name, &value);
    return CFBridgingRelease(value);
}

static BOOL matchesMonitor(CGRect frame, NSDictionary *monitor) {
    if (!monitor) return YES;
    CGRect bounds = CGRectMake([monitor[@"x"] doubleValue], [monitor[@"y"] doubleValue], [monitor[@"width"] doubleValue], [monitor[@"height"] doubleValue]);
    return CGRectContainsPoint(bounds, CGPointMake(CGRectGetMidX(frame), CGRectGetMidY(frame)));
}

static BOOL statusAtPoint(AXUIElementRef system, pid_t pid, NSString *identifier, CGPoint point) {
    AXUIElementRef hit = NULL;
    if (AXUIElementCopyElementAtPosition(system, point.x, point.y, &hit) != kAXErrorSuccess || !hit) return NO;
    id element = CFBridgingRelease(hit);
    for (NSUInteger depth = 0; element && depth < 8; depth++) {
        AXUIElementRef current = (__bridge AXUIElementRef)element;
        if ([attribute(current, CFSTR("AXIdentifier")) isEqual:identifier]) return YES;
        pid_t owner = 0;
        AXUIElementGetPid(current, &owner);
        if (owner == pid && [attribute(current, kAXRoleAttribute) isEqual:(__bridge NSString *)kAXMenuBarItemRole] && [attribute(current, kAXTitleAttribute) length] == 0) return YES;
        element = attribute(current, kAXParentAttribute);
    }
    return NO;
}

static NSDictionary *visibleStatusItem(AXUIElementRef system, pid_t pid, NSString *identifier, NSDictionary *monitor) {
    double screenTop = NSScreen.screens.firstObject.frame.size.height;
    for (NSScreen *screen in NSScreen.screens) {
        NSRect screenFrame = screen.frame;
        CGRect bounds = CGRectMake(NSMinX(screenFrame), screenTop - NSMaxY(screenFrame), screenFrame.size.width, screenFrame.size.height);
        if (!matchesMonitor(bounds, monitor)) continue;
        double y = bounds.origin.y + MAX(12, NSStatusBar.systemStatusBar.thickness / 2);
        for (double x = CGRectGetMaxX(bounds) - 3; x >= CGRectGetMinX(bounds); x -= 6) {
            if (!statusAtPoint(system, pid, identifier, CGPointMake(x, y))) continue;
            double left = x, right = x, top = y, bottom = y;
            while (x - left < 100 && statusAtPoint(system, pid, identifier, CGPointMake(left - 1, y))) left--;
            while (right - x < 100 && statusAtPoint(system, pid, identifier, CGPointMake(right + 1, y))) right++;
            while (top > CGRectGetMinY(bounds) && y - top < 60 && statusAtPoint(system, pid, identifier, CGPointMake(x, top - 1))) top--;
            while (bottom - y < 60 && statusAtPoint(system, pid, identifier, CGPointMake(x, bottom + 1))) bottom++;
            return @{ @"x":@(left), @"y":@(top), @"width":@(right - left + 1), @"height":@(bottom - top + 1), @"source":@"accessibility-hit-test" };
        }
    }
    return nil;
}

static NSDictionary *statusItem(pid_t pid, NSDictionary *monitor, BOOL validateHit) {
    AXUIElementRef application = AXUIElementCreateApplication(pid);
    id extras = attribute(application, kAXExtrasMenuBarAttribute);
    CFRelease(application);
    if (!extras) return nil;

    NSArray *items = attribute((__bridge AXUIElementRef)extras, kAXChildrenAttribute);
    for (id item in items) {
        AXUIElementRef element = (__bridge AXUIElementRef)item;
        if (![attribute(element, kAXRoleAttribute) isEqual:(__bridge NSString *)kAXMenuBarItemRole]) continue;
        id position = attribute(element, kAXPositionAttribute);
        id size = attribute(element, kAXSizeAttribute);
        if (!position || !size) continue;
        CGPoint point;
        CGSize dimensions;
        if (!AXValueGetValue((__bridge AXValueRef)position, kAXValueCGPointType, &point) || !AXValueGetValue((__bridge AXValueRef)size, kAXValueCGSizeType, &dimensions)) continue;
        CGRect frame = { point, dimensions };
        if (dimensions.width <= 0 || dimensions.width > 100 || dimensions.height <= 0 || dimensions.height > 100 || !matchesMonitor(frame, monitor)) continue;
        NSString *identifier = attribute(element, CFSTR("AXIdentifier"));
        NSString *expectedIdentifier = [NSString stringWithFormat:@"anyq-status-%d", pid];
        if (validateHit || [identifier isEqual:expectedIdentifier]) {
            AXUIElementRef system = AXUIElementCreateSystemWide();
            // Some macOS 26 hosts report a stale status-item frame. Validate
            // against the visible native hit target before posting mouse input.
            BOOL visible = statusAtPoint(system, pid, expectedIdentifier, CGPointMake(CGRectGetMidX(frame), CGRectGetMidY(frame)));
            NSDictionary *actual = visible ? nil : visibleStatusItem(system, pid, expectedIdentifier, monitor);
            CFRelease(system);
            if (!visible) return actual;
        }
        return @{ @"x":@(point.x), @"y":@(point.y), @"width":@(dimensions.width), @"height":@(dimensions.height), @"source":@"accessibility" };
    }
    return nil;
}

static void key(CGKeyCode code, CGEventFlags flags) {
    for (int down = 1; down >= 0; down--) {
        CGEventRef event = CGEventCreateKeyboardEvent(NULL, code, down);
        // Each shortcut releases its modifiers before the next operation.
        CGEventSetFlags(event, down ? flags : 0);
        CGEventPost(kCGHIDEventTap, event);
        CFRelease(event);
    }
}

static id findIdentifier(AXUIElementRef element, NSString *identifier, NSString *role, NSUInteger depth) {
    if (depth > 40) return nil;
    if ([attribute(element, CFSTR("AXIdentifier")) isEqual:identifier] && (!role || [attribute(element, kAXRoleAttribute) isEqual:role])) {
        id position = attribute(element, kAXPositionAttribute);
        id size = attribute(element, kAXSizeAttribute);
        CGPoint point;
        CGSize dimensions;
        if (position && size && AXValueGetValue((__bridge AXValueRef)position, kAXValueCGPointType, &point) && AXValueGetValue((__bridge AXValueRef)size, kAXValueCGSizeType, &dimensions) && dimensions.width > 0 && dimensions.height > 0) {
            return @{ @"x":@(point.x), @"y":@(point.y), @"width":@(dimensions.width), @"height":@(dimensions.height) };
        }
    }
    NSArray *children = attribute(element, kAXChildrenAttribute);
    for (id child in children) {
        id found = findIdentifier((__bridge AXUIElementRef)child, identifier, role, depth + 1);
        if (found) return found;
    }
    return nil;
}

static id windowControl(AXUIElementRef application, NSString *identifier, NSString *role) {
    // AppKit can expose a popover as a top-level sibling of the main window.
    // Restrict control lookup to those surfaces so it never expands system menus.
    for (id child in attribute(application, kAXChildrenAttribute)) {
        AXUIElementRef element = (__bridge AXUIElementRef)child;
        id surface = attribute(element, kAXRoleAttribute);
        if (![surface isEqual:(__bridge NSString *)kAXWindowRole]
            && ![surface isEqual:(__bridge NSString *)kAXPopoverRole]) continue;

        id found = findIdentifier(element, identifier, role, 0);
        if (found) return found;
    }
    return nil;
}

static id visibleButton(AXUIElementRef element, NSString *title, NSUInteger depth) {
    if (depth > 40) return nil;
    if ([attribute(element, kAXRoleAttribute) isEqual:(__bridge NSString *)kAXButtonRole]
        && ([attribute(element, kAXTitleAttribute) isEqual:title] || [attribute(element, kAXDescriptionAttribute) isEqual:title])
        && [attribute(element, kAXEnabledAttribute) boolValue]) {
        CGPoint point;
        CGSize size;
        id position = attribute(element, kAXPositionAttribute), dimensions = attribute(element, kAXSizeAttribute);
        if (position && dimensions && AXValueGetValue((__bridge AXValueRef)position, kAXValueCGPointType, &point)
            && AXValueGetValue((__bridge AXValueRef)dimensions, kAXValueCGSizeType, &size) && size.width > 0 && size.height > 0) {
            AXUIElementRef system = AXUIElementCreateSystemWide(), hit = NULL;
            AXUIElementCopyElementAtPosition(system, point.x + size.width / 2, point.y + size.height / 2, &hit);
            CFRelease(system);
            id candidate = CFBridgingRelease(hit);
            for (NSUInteger ancestor = 0; candidate && ancestor < 8; ancestor++) {
                AXUIElementRef current = (__bridge AXUIElementRef)candidate;
                if ([attribute(current, kAXRoleAttribute) isEqual:(__bridge NSString *)kAXButtonRole]
                    && ([attribute(current, kAXTitleAttribute) isEqual:title] || [attribute(current, kAXDescriptionAttribute) isEqual:title])) {
                    return @{ @"x":@(point.x), @"y":@(point.y), @"width":@(size.width), @"height":@(size.height) };
                }
                candidate = attribute(current, kAXParentAttribute);
            }
        }
    }
    for (id child in attribute(element, kAXChildrenAttribute)) {
        id found = visibleButton((__bridge AXUIElementRef)child, title, depth + 1);
        if (found) return found;
    }
    return nil;
}

static void accessibilityTree(AXUIElementRef element, NSMutableArray *result, NSUInteger depth) {
    if (depth > 40 || result.count > 5000) return;
    NSMutableDictionary *item = [NSMutableDictionary dictionaryWithDictionary:@{ @"depth":@(depth) }];
    for (NSString *key in @[@"AXRole", @"AXIdentifier", @"AXTitle", @"AXDescription", @"AXHidden"]) {
        id value = attribute(element, (__bridge CFStringRef)key);
        if ([value isKindOfClass:NSString.class] || [value isKindOfClass:NSNumber.class]) item[key] = value;
    }
    [result addObject:item];
    for (id child in attribute(element, kAXChildrenAttribute)) {
        accessibilityTree((__bridge AXUIElementRef)child, result, depth + 1);
    }
}

static id perform(NSDictionary *command) {
    NSString *action = command[@"action"];
    if ([action isEqual:@"focused-button"]) {
        AXUIElementRef application = AXUIElementCreateApplication([command[@"pid"] intValue]);
        id focused = attribute(application, kAXFocusedWindowAttribute);
        CFRelease(application);
        id found = focused ? visibleButton((__bridge AXUIElementRef)focused, command[@"title"], 0) : nil;
        return found ?: [NSNull null];
    }
    if ([action isEqual:@"cursor-position"]) {
        CGEventRef event = CGEventCreate(NULL);
        CGPoint point = CGEventGetLocation(event);
        CFRelease(event);
        return @{ @"x":@(point.x), @"y":@(point.y) };
    }
    if ([action isEqual:@"window-order"]) {
        NSArray *all = CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly, kCGNullWindowID));
        NSMutableArray *result = [NSMutableArray array];
        for (NSDictionary *window in all) {
            if ([window[(id)kCGWindowLayer] intValue] != 0) continue;
            [result addObject:@{ @"pid":window[(id)kCGWindowOwnerPID], @"handle":window[(id)kCGWindowNumber] }];
        }
        return result;
    }
    if ([action isEqual:@"fixture-window"]) {
        if (![command[@"visible"] boolValue]) {
            [fixtureWindow close];
            fixtureWindow = nil;
            [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
            return @YES;
        }
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        if (!fixtureWindow) {
            fixtureWindow = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 900, 600) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
            fixtureWindow.releasedWhenClosed = NO;
            fixtureWindow.title = @"Independent application fixture";
            [fixtureWindow center];
        }
        [fixtureWindow makeKeyAndOrderFront:nil];
        [NSApp activateIgnoringOtherApps:YES];
        return @{ @"pid":@(getpid()), @"handle":@(fixtureWindow.windowNumber) };
    }
    if ([action isEqual:@"capabilities"]) return @{ @"input":@(CGPreflightPostEventAccess()), @"capture":@(CGPreflightScreenCaptureAccess()), @"screens":@(NSScreen.screens.count) };
    if ([action isEqual:@"double-click-interval"]) return @(NSEvent.doubleClickInterval);
    if ([action isEqual:@"ax-tree"]) {
        AXUIElementRef application = AXUIElementCreateApplication([command[@"pid"] intValue]);
        NSMutableArray *result = [NSMutableArray array];
        accessibilityTree(application, result, 0);
        CFRelease(application);
        return result;
    }
    if ([action isEqual:@"ax-rect"]) {
        AXUIElementRef application = AXUIElementCreateApplication([command[@"pid"] intValue]);
        id found = windowControl(application, command[@"identifier"], command[@"role"]);
        CFRelease(application);
        return found ?: [NSNull null];
    }
    if ([action isEqual:@"windows"]) return windows([command[@"pid"] intValue]);
    if ([action isEqual:@"process-path"]) {
        char path[PROC_PIDPATHINFO_MAXSIZE];
        int length = proc_pidpath([command[@"pid"] intValue], path, sizeof(path));
        NSCAssert(length > 0, @"Cannot inspect owner executable path");
        return [NSString stringWithUTF8String:path];
    }
    if ([action isEqual:@"application-state"]) {
        NSRunningApplication *application = [NSRunningApplication runningApplicationWithProcessIdentifier:[command[@"pid"] intValue]];
        return @{ @"running":@(application && !application.terminated), @"regular":@(application && application.activationPolicy == NSApplicationActivationPolicyRegular), @"accessory":@(application && application.activationPolicy == NSApplicationActivationPolicyAccessory), @"active":@(application.active) };
    }
    if ([action isEqual:@"focused-input"]) {
        AXUIElementRef system = AXUIElementCreateSystemWide();
        id focusedApplication = attribute(system, kAXFocusedApplicationAttribute);
        CFRelease(system);
        if (!focusedApplication) return NSNull.null;
        pid_t pid = 0;
        AXUIElementGetPid((__bridge AXUIElementRef)focusedApplication, &pid);
        if (pid != [command[@"pid"] intValue]) return NSNull.null;
        id input = attribute((__bridge AXUIElementRef)focusedApplication, kAXFocusedUIElementAttribute);
        if (!input) return NSNull.null;
        NSString *role = attribute((__bridge AXUIElementRef)input, kAXRoleAttribute);
        if (![@[@"AXTextField", @"AXComboBox", @"AXTextArea"] containsObject:role]) return NSNull.null;
        id value = attribute((__bridge AXUIElementRef)input, kAXValueAttribute);
        return @{ @"role":role, @"value":value ?: NSNull.null };
    }
    if ([action isEqual:@"focus"]) {
        NSRunningApplication *application = [NSRunningApplication runningApplicationWithProcessIdentifier:[command[@"pid"] intValue]];
        if (application.active) return @YES;
        [application activateWithOptions:0];
        return @NO;
    }
    if ([action isEqual:@"clipboard-clear"]) {
        [NSPasteboard.generalPasteboard clearContents];
        return @YES;
    }
    if ([action isEqual:@"clipboard-text"]) return [NSPasteboard.generalPasteboard stringForType:NSPasteboardTypeString] ?: @"";
    if ([action isEqual:@"menu-open"]) {
        for (NSDictionary *window in windows([command[@"pid"] intValue])) {
            if ([window[@"layer"] intValue] >= 100 && [window[@"width"] intValue] > 100 && [window[@"height"] intValue] > 50) return @YES;
        }
        return @NO;
    }
    if ([action isEqual:@"tray"]) {
        // macOS 26 hosts status-item windows in Control Center. Accessibility
        // retains the item's application ownership and global click bounds.
        NSDictionary *item = statusItem([command[@"pid"] intValue], command[@"monitor"], [command[@"validate_hit"] boolValue]);
        if (item) return item;

        for (NSDictionary *window in windows([command[@"pid"] intValue])) {
            CGRect frame = CGRectMake([window[@"x"] doubleValue], [window[@"y"] doubleValue], [window[@"width"] doubleValue], [window[@"height"] doubleValue]);
            if (matchesMonitor(frame, command[@"monitor"]) && [window[@"layer"] intValue] >= 20 && frame.size.width <= 100 && frame.size.height <= 100) return window;
        }
        return [NSNull null];
    }
    if ([action isEqual:@"monitors"]) {
        NSMutableArray *result = [NSMutableArray array];
        double top = NSScreen.screens.firstObject.frame.size.height;
        for (NSScreen *screen in NSScreen.screens) {
            NSRect rect = screen.visibleFrame;
            NSRect frame = screen.frame;
            NSNumber *identifier = screen.deviceDescription[@"NSScreenNumber"];
            [result addObject:@{ @"id":identifier, @"primary":@([identifier unsignedIntValue] == CGMainDisplayID()), @"x":@(rect.origin.x), @"y":@(top - rect.origin.y - rect.size.height), @"width":@(rect.size.width), @"height":@(rect.size.height), @"scale":@(screen.backingScaleFactor), @"bounds":@{ @"x":@(frame.origin.x), @"y":@(top - frame.origin.y - frame.size.height), @"width":@(frame.size.width), @"height":@(frame.size.height) } }];
        }
        return result;
    }
    if ([action isEqual:@"tray-monitor"]) {
        NSCAssert(getenv("GITHUB_ACTIONS") && strcmp(getenv("GITHUB_ACTIONS"), "true") == 0, @"Display fixtures require disposable CI");
        CGDirectDisplayID target = [command[@"monitor"] unsignedIntValue];
        CGRect origin = CGDisplayBounds(target);
        CGDisplayConfigRef configuration;
        NSCAssert(CGBeginDisplayConfiguration(&configuration) == kCGErrorSuccess, @"Primary display configuration failed");
        for (NSScreen *screen in NSScreen.screens) {
            CGDirectDisplayID identifier = [screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue];
            CGRect bounds = CGDisplayBounds(identifier);
            NSCAssert(CGConfigureDisplayOrigin(configuration, identifier, bounds.origin.x - origin.origin.x, bounds.origin.y - origin.origin.y) == kCGErrorSuccess, @"Primary display origin failed");
        }
        NSCAssert(CGCompleteDisplayConfiguration(configuration, kCGConfigureForSession) == kCGErrorSuccess, @"Primary display commit failed");
        return @YES;
    }
    if ([action isEqual:@"displays"]) {
        displays = [NSMutableArray array];
        for (NSDictionary *spec in command[@"displays"]) {
            unsigned int width = [spec[@"width"] unsignedIntValue];
            unsigned int height = [spec[@"height"] unsignedIntValue];
            unsigned int scale = [spec[@"scale"] unsignedIntValue];
            CGVirtualDisplayDescriptor *descriptor = [CGVirtualDisplayDescriptor new];
            descriptor.queue = dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0);
            descriptor.name = @"anyq CI display";
            descriptor.vendorID = 505;
            descriptor.productID = 1;
            descriptor.serialNum = descriptor.serialNumber = (unsigned int)displays.count + 1;
            descriptor.maxPixelsWide = width * scale;
            descriptor.maxPixelsHigh = height * scale;
            descriptor.sizeInMillimeters = CGSizeMake(width * 0.25, height * 0.25);
            descriptor.whitePoint = CGPointMake(0.3125, 0.3291);
            descriptor.redPrimary = CGPointMake(0.6797, 0.3203);
            descriptor.greenPrimary = CGPointMake(0.2559, 0.6983);
            descriptor.bluePrimary = CGPointMake(0.1494, 0.0557);
            CGVirtualDisplay *display = [[CGVirtualDisplay alloc] initWithDescriptor:descriptor];
            NSCAssert(display != nil, @"Virtual display creation failed");
            CGVirtualDisplaySettings *settings = [CGVirtualDisplaySettings new];
            settings.hiDPI = scale == 2;
            settings.modes = @[[[CGVirtualDisplayMode alloc] initWithWidth:width height:height refreshRate:60]];
            NSCAssert([display applySettings:settings], @"Virtual display mode failed");
            [displays addObject:display];
        }
        CGDisplayConfigRef configuration;
        NSCAssert(CGBeginDisplayConfiguration(&configuration) == kCGErrorSuccess, @"Display configuration failed");
        NSUInteger index = 0;
        for (NSDictionary *spec in command[@"displays"]) {
            CGVirtualDisplay *display = displays[index++];
            NSCAssert(CGConfigureDisplayOrigin(configuration, display.displayID, [spec[@"x"] intValue], [spec[@"y"] intValue]) == kCGErrorSuccess, @"Display origin failed");
        }
        NSCAssert(CGCompleteDisplayConfiguration(configuration, kCGConfigureForSession) == kCGErrorSuccess, @"Display commit failed");
        return @(displays.count);
    }
    NSCAssert(CGPreflightPostEventAccess(), @"Native input requires Accessibility permission");
    if ([action isEqual:@"move"]) {
        CGEventRef event = CGEventCreateMouseEvent(NULL, kCGEventMouseMoved, CGPointMake([command[@"x"] doubleValue], [command[@"y"] doubleValue]), kCGMouseButtonLeft);
        CGEventSetFlags(event, 0);
        CGEventPost(kCGHIDEventTap, event);
        CFRelease(event);
    } else if ([action isEqual:@"click"]) {
        CGPoint point = CGPointMake([command[@"x"] doubleValue], [command[@"y"] doubleValue]);
        BOOL right = [command[@"right"] boolValue];
        CGEventRef move = CGEventCreateMouseEvent(NULL, kCGEventMouseMoved, point, kCGMouseButtonLeft);
        CGEventSetFlags(move, 0);
        CGEventPost(kCGHIDEventTap, move);
        CFRelease(move);
        int clicks = [command[@"double_click"] boolValue] ? 2 : 1;
        for (int click = 1; click <= clicks; click++) {
            if (click > 1) {
                double interval = command[@"click_interval"] ? [command[@"click_interval"] doubleValue] : MIN(0.04, NSEvent.doubleClickInterval / 4);
                [NSThread sleepForTimeInterval:interval];
            }
            for (int down = 1; down >= 0; down--) {
                CGEventType type = right ? (down ? kCGEventRightMouseDown : kCGEventRightMouseUp) : (down ? kCGEventLeftMouseDown : kCGEventLeftMouseUp);
                CGEventRef event = CGEventCreateMouseEvent(NULL, type, point, right ? kCGMouseButtonRight : kCGMouseButtonLeft);
                CGEventSetFlags(event, 0);
                // Popover activation can reset AppKit's click count between presses.
                // Exercise physical timing instead of preclassifying the second click.
                CGEventSetIntegerValueField(event, kCGMouseEventClickState, 1);
                CGEventPost(kCGHIDEventTap, event);
                CFRelease(event);
            }
        }
    } else if ([action isEqual:@"key"]) {
        key([command[@"code"] unsignedShortValue], [command[@"flags"] unsignedLongLongValue]);
    } else if ([action isEqual:@"type"]) {
        NSCAssert(getenv("GITHUB_ACTIONS") && strcmp(getenv("GITHUB_ACTIONS"), "true") == 0, @"Clipboard fixtures require disposable CI");
        [NSPasteboard.generalPasteboard clearContents];
        [NSPasteboard.generalPasteboard setString:command[@"text"] forType:NSPasteboardTypeString];
        key(9, kCGEventFlagMaskCommand);
    } else {
        [NSException raise:@"Unknown action" format:@"%@", action];
    }
    return @YES;
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
        char *line = NULL;
        size_t capacity = 0;
        while (getline(&line, &capacity, stdin) > 0) {
            @autoreleasepool {
                NSDictionary *reply;
                @try {
                    NSData *data = [[NSString stringWithUTF8String:line] dataUsingEncoding:NSUTF8StringEncoding];
                    NSDictionary *command = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
                    reply = @{ @"ok":@YES, @"value":perform(command) };
                } @catch (NSException *exception) {
                    reply = @{ @"ok":@NO, @"error":exception.reason ?: @"Native operation failed" };
                }
                NSData *encoded = [NSJSONSerialization dataWithJSONObject:reply options:0 error:nil];
                puts([[NSString alloc] initWithData:encoded encoding:NSUTF8StringEncoding].UTF8String);
                fflush(stdout);
                [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
            }
        }
        free(line);
    }
}
