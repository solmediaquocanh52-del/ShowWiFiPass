#import <UIKit/UIKit.h>
#import <objc/runtime.h>

#define SWP_DOMAIN CFSTR("com.vn.showwifipass")

// kSWPDone: @1 = ô Wi-Fi (hành vi 1.0.0), @2 = ô mật khẩu mọi app (1.0.1)
static const void *kSWPDone = &kSWPDone;
static const void *kSWPButton = &kSWPButton;

static BOOL prefBool(CFStringRef key, BOOL def) {
    CFPreferencesAppSynchronize(SWP_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyAppValue(key, SWP_DOMAIN);
    if (!v) return def;
    BOOL r = def;
    if (CFGetTypeID(v) == CFBooleanGetTypeID()) r = CFBooleanGetValue(v);
    else if (CFGetTypeID(v) == CFNumberGetTypeID()) { int n = 0; CFNumberGetValue(v, kCFNumberIntType, &n); r = (n != 0); }
    CFRelease(v);
    return r;
}

static NSString *prefString(CFStringRef key) {
    CFPreferencesAppSynchronize(SWP_DOMAIN);
    CFPropertyListRef v = CFPreferencesCopyAppValue(key, SWP_DOMAIN);
    if (!v) return nil;
    NSString *r = nil;
    if (CFGetTypeID(v) == CFStringGetTypeID()) r = [(__bridge NSString *)v copy];
    CFRelease(v);
    return r;
}

// App tài chính: chế độ "Mọi app" không bao giờ gắn nút mắt vào các app này.
// Bundle ID đã đối chiếu iTunes Lookup/Search (bản iOS, store VN) ngày 2026-12-11.
static BOOL isExcludedApp(NSString *bundleID) {
    if (!bundleID.length) return YES;
    NSString *bid = [bundleID lowercaseString];
    if ([bid containsString:@"bank"]) return YES;
    static NSSet<NSString *> *blocked = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        blocked = [NSSet setWithArray:@[
            @"com.vcb.vcb",                        // VCB Digibank
            @"vn.com.techcombank.bb.app",          // Techcombank Mobile
            @"com.mbmobile",                       // MB Bank
            @"mobileapp.acb.com.vn",               // ACB ONE
            @"com.acb.acbb.prod",                  // ACB ONE Biz
            @"com.vnp.vpbankonline",               // VPBank NEO
            @"com.fpt.tpb.emobile",                // TPBank Mobile
            @"com.tpb.ecorpmobile",                // TPBank Biz
            @"com.bidv.smartbanking",              // BIDV SmartBanking
            @"com.bidv.ibank",                     // BIDV iBank
            @"com.vnp.agribank",                   // Agribank Plus
            @"com.vietinbank.mobilebanking",       // VietinBank iPay
            @"com.vietinbank.dbs.efast",           // VietinBank eFAST One
            @"com.sacombank.ewallet",              // SACOMBANK PAY
            @"com.sacombank.sacombank",            // SACOMBANK mBanking
            @"com.mservice.com.vn.momotransfer",   // MoMo
            @"vn.com.vng.zalopay",                 // ZaloPay
            @"com.vib.myvib2prod",                 // MyVIB
            @"com.vnpay.hdbank",                   // HDBank
        ]];
    });
    if ([blocked containsObject:bid]) return YES;
    // Danh sách người dùng tự thêm trong Cài đặt: bundle ID cách nhau dấu phẩy/chấm phẩy/xuống dòng
    NSString *extra = prefString(CFSTR("excludeApps"));
    if (extra.length) {
        NSCharacterSet *sep = [NSCharacterSet characterSetWithCharactersInString:@",;\n"];
        for (NSString *part in [extra componentsSeparatedByCharactersInSet:sep]) {
            NSString *item = [[part stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] lowercaseString];
            if (item.length && [item isEqualToString:bid]) return YES;
        }
    }
    return NO;
}

static BOOL classLooksWiFi(Class c) {
    if (!c) return NO;
    NSString *n = [NSStringFromClass(c) lowercaseString];
    if ([n hasPrefix:@"wf"] || [n containsString:@"wifi"] || [n containsString:@"airport"]) return YES;
    const char *img = class_getImageName(c);
    if (img) {
        NSString *s = [[NSString stringWithUTF8String:img] lowercaseString];
        if ([s containsString:@"wifi"] || [s containsString:@"airport"]) return YES;
    }
    return NO;
}

static NSString *chainDescription(UITextField *tf) {
    NSMutableArray *a = [NSMutableArray array];
    UIResponder *r = tf; int g = 0;
    while (r && g++ < 40) {
        [a addObject:NSStringFromClass([r class])];
        if ([r isKindOfClass:[UIViewController class]]) {
            UIViewController *p = ((UIViewController *)r).presentingViewController; int k = 0;
            while (p && k++ < 10) { [a addObject:[@"presenter:" stringByAppendingString:NSStringFromClass([p class])]]; p = p.presentingViewController; }
        }
        r = r.nextResponder;
    }
    return [a componentsJoinedByString:@" > "];
}

static BOOL isWiFiField(UITextField *tf) {
    UIResponder *r = tf; int g = 0;
    while (r && g++ < 40) {
        if (classLooksWiFi([r class])) return YES;
        if ([r isKindOfClass:[UIViewController class]]) {
            UIViewController *p = ((UIViewController *)r).presentingViewController; int k = 0;
            while (p && k++ < 10) {
                if (classLooksWiFi([p class])) return YES;
                for (UIViewController *c in p.childViewControllers) if (classLooksWiFi([c class])) return YES;
                p = p.presentingViewController;
            }
        }
        r = r.nextResponder;
    }
    return NO;
}

static void updateIcon(UIButton *b, BOOL secure) {
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightRegular];
    [b setImage:[UIImage systemImageNamed:(secure ? @"eye.slash" : @"eye") withConfiguration:cfg] forState:UIControlStateNormal];
}

static void setSecure(UITextField *tf, UIButton *b, BOOL secure) {
    NSString *text = tf.text;
    NSInteger loc = 0, len = 0;
    UITextRange *sel = tf.selectedTextRange;
    if (sel) {
        loc = [tf offsetFromPosition:tf.beginningOfDocument toPosition:sel.start];
        len = [tf offsetFromPosition:sel.start toPosition:sel.end];
    }
    tf.secureTextEntry = secure;
    // Workaround: đổi secureTextEntry khi đang gõ có thể làm mất/đổi chữ
    tf.text = nil;
    tf.text = text;
    if (sel) {
        UITextPosition *s = [tf positionFromPosition:tf.beginningOfDocument offset:loc];
        UITextPosition *e = s ? [tf positionFromPosition:s offset:len] : nil;
        if (s && e) tf.selectedTextRange = [tf textRangeFromPosition:s toPosition:e];
    }
    updateIcon(b, secure);
}

static void setupField(UITextField *tf) {
    if (objc_getAssociatedObject(tf, kSWPDone)) return;
    if (!tf.secureTextEntry) return;
    if (!prefBool(CFSTR("enabled"), YES)) return;

    NSString *bundleID = [NSBundle mainBundle].bundleIdentifier;
    BOOL inPrefs = [bundleID isEqualToString:@"com.apple.Preferences"];
    if (prefBool(CFSTR("debug"), NO)) NSLog(@"[ShowWiFiPass] secure field in %@: %@", bundleID, chainDescription(tf));

    BOOL wifiOK = isWiFiField(tf) || (inPrefs && prefBool(CFSTR("allSecure"), NO));
    BOOL everywhereOK = prefBool(CFSTR("everywhere"), NO) && !isExcludedApp(bundleID);
    if (!wifiOK && !everywhereOK) return;
    if (tf.rightView) return; // app đã có sẵn nút mắt/nút xoá: không gắn chồng

    objc_setAssociatedObject(tf, kSWPDone, wifiOK ? @1 : @2, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = CGRectMake(0, 0, 38, 30);
    b.tintColor = [UIColor secondaryLabelColor];
    updateIcon(b, YES);
    objc_setAssociatedObject(tf, kSWPButton, b, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    __weak UITextField *wtf = tf;
    __weak UIButton *wb = b;
    [b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a) {
        UITextField *t = wtf; UIButton *bb = wb;
        if (!t || !bb) return;
        // Tắt công tắc trong Cài đặt thì lần bấm kế tiếp tự gỡ nút và ẩn pass lại
        BOOL modeEverywhere = [objc_getAssociatedObject(t, kSWPDone) intValue] == 2;
        if (!prefBool(CFSTR("enabled"), YES) || (modeEverywhere && !prefBool(CFSTR("everywhere"), NO))) {
            if (!t.secureTextEntry) setSecure(t, bb, YES);
            if (t.rightView == bb) t.rightView = nil;
            objc_setAssociatedObject(t, kSWPDone, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(t, kSWPButton, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            return;
        }
        setSecure(t, bb, !t.secureTextEntry);
    }] forControlEvents:UIControlEventTouchUpInside];

    tf.rightView = b;
    tf.rightViewMode = UITextFieldViewModeAlways;

    // "Mặc định hiện" chỉ áp cho ô Wi-Fi; ô mật khẩu app khác luôn bắt đầu ở dạng ẩn
    if (wifiOK && prefBool(CFSTR("defaultVisible"), NO)) setSecure(tf, b, NO);
}

%hook UITextField
- (void)didMoveToWindow {
    %orig;
    if (self.window) setupField(self);
}
- (BOOL)becomeFirstResponder {
    BOOL r = %orig;
    setupField(self);
    return r;
}
- (void)setSecureTextEntry:(BOOL)secure {
    %orig;
    if (secure) setupField(self);
}
- (BOOL)resignFirstResponder {
    BOOL r = %orig;
    // Ô mọi-app: rời ô nhập là tự ẩn pass lại, tránh lộ trong ảnh chụp app switcher
    NSNumber *mode = objc_getAssociatedObject(self, kSWPDone);
    UIButton *b = objc_getAssociatedObject(self, kSWPButton);
    if (mode.intValue == 2 && b && !self.secureTextEntry) setSecure(self, b, YES);
    return r;
}
%end

%ctor {
    if (prefBool(CFSTR("debug"), NO))
        NSLog(@"[ShowWiFiPass] 1.0.1 nạp vào %@", [NSBundle mainBundle].bundleIdentifier);
}
