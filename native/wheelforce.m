// WheelForce: force feedback, rotation range and shift lights for Logitech wheels, plus DualSense trigger resistance, on macOS.
// Protocols: Logitech classic 7-byte output reports (G25, G27, G29, DFGT, G923 PS) and HID++ 2.0 feature 0x8123 (G920, G923 Xbox).
// Anything else falls back to Apple's ForceFeedback framework when a vendor driver provides it. All device traffic runs on one thread.
#import <Foundation/Foundation.h>
#import <GameController/GameController.h>
#import <IOKit/hid/IOHIDManager.h>
#import <ForceFeedback/ForceFeedback.h>
#include <stdatomic.h>
#include <math.h>
#include "gdextension_interface.h"

typedef enum { LINK_NONE, LINK_CLASSIC, LINK_HIDPP, LINK_FF } Link;
static _Atomic float want_force, want_damp, want_leds; static _Atomic int want_range = 900, want_scan = 1, quit_flag;
static char status_text[320] = "No force feedback wheel is connected."; static NSLock *status_lock; static NSThread *thread;
static IOHIDManagerRef mgr; static IOHIDDeviceRef dev; static Link link_kind; static int pid, sent_range, sent_leds = -1; static float sent_force = 9, sent_damp = 9; static char dev_name[128]; static uint8_t inbuf[64];
static int hpp_feature, hpp_slot, hpp_wait; static double hpp_time; static FFDeviceObjectReference ff_dev; static FFEffectObjectReference ff_eff; static LONG ff_mag; static FFCONSTANTFORCE ff_cf; static FFEFFECT ff_e; static DWORD ff_axes[1] = {FFJOFS_X}; static LONG ff_dir[1] = {0};

static void set_status(const char *fmt, ...) { char b[320]; va_list a; va_start(a, fmt); vsnprintf(b, sizeof b, fmt, a); va_end(a); [status_lock lock]; strlcpy(status_text, b, sizeof status_text); [status_lock unlock]; }
static int prop(IOHIDDeviceRef d, CFStringRef k) { int v = 0; CFTypeRef r = IOHIDDeviceGetProperty(d, k); if (r && CFGetTypeID(r) == CFNumberGetTypeID()) CFNumberGetValue(r, kCFNumberIntType, &v); return v; }
static IOReturn out(const uint8_t *b, CFIndex n, int report) { return dev ? IOHIDDeviceSetReport(dev, kIOHIDReportTypeOutput, report, b, n) : kIOReturnNoDevice; }
static IOReturn classic(uint8_t a, uint8_t b, uint8_t c, uint8_t d, uint8_t e, uint8_t f, uint8_t g) { uint8_t r[7] = {a, b, c, d, e, f, g}; return out(r, 7, 0); }
// HID++ long (20 bytes) report. fn is function << 4 | software id.
static IOReturn hpp(int feature, int fn, const uint8_t *p, int n) { uint8_t r[20] = {0x11, 0xff, (uint8_t)feature, (uint8_t)fn}; memcpy(r + 4, p, n > 16 ? 16 : n); return out(r, 20, 0x11); }
static void hpp_const(float f, bool fresh) { int v = (int)lrintf(f * 32000); uint8_t p[14] = {fresh ? 0 : (uint8_t)hpp_slot, 0x80, 0, 0, 0, 0, (uint8_t)((v >> 8) & 255), (uint8_t)(v & 255)}; if (hpp(hpp_feature, 0x21, p, 14) == kIOReturnSuccess && fresh) hpp_wait = 2; }
static void on_input(void *ctx, IOReturn res, void *sender, IOHIDReportType t, uint32_t id, uint8_t *b, CFIndex n) {
	if (link_kind != LINK_HIDPP || n < 5 || (b[0] != 0x11 && b[0] != 0x12)) return;
	if (hpp_wait == 1 && b[2] == 0x00 && b[3] == 0x01) {
		hpp_feature = b[4]; hpp_wait = 0; if (!hpp_feature) { set_status("%s: connected, but it does not offer force feedback.", dev_name); link_kind = LINK_NONE; return; }
		uint8_t z[1] = {0}; hpp(hpp_feature, 0x11, z, 1); hpp_const(0, true); sent_range = 0; set_status("%s: force feedback ready (HID++).", dev_name);
	} else if (hpp_wait == 2 && b[2] == hpp_feature && b[3] == 0x21) { hpp_slot = b[4]; hpp_wait = 0; }
}
static void drop(void) {
	if (ff_dev) { if (ff_eff) FFDeviceReleaseEffect(ff_dev, ff_eff); FFReleaseDevice(ff_dev); ff_dev = NULL; ff_eff = NULL; }
	if (dev) { IOHIDDeviceUnscheduleFromRunLoop(dev, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode); IOHIDDeviceClose(dev, kIOHIDOptionsTypeNone); CFRelease(dev); dev = NULL; }
	link_kind = LINK_NONE; hpp_feature = hpp_slot = hpp_wait = 0; sent_force = sent_damp = 9; sent_range = 0; sent_leds = -1;
}
static bool open_ff(IOHIDDeviceRef d) {
	io_service_t s = IOHIDDeviceGetService(d); if (!s || FFIsForceFeedback(s) != FF_OK || FFCreateDevice(s, &ff_dev) != FF_OK) return false;
	FFDeviceSendForceFeedbackCommand(ff_dev, FFSFFC_RESET); FFDeviceSendForceFeedbackCommand(ff_dev, FFSFFC_SETACTUATORSON); ff_cf.lMagnitude = 0; memset(&ff_e, 0, sizeof ff_e); ff_e.dwSize = sizeof ff_e; ff_e.dwFlags = FFEFF_CARTESIAN | FFEFF_OBJECTOFFSETS; ff_e.dwDuration = FF_INFINITE; ff_e.dwGain = 10000; ff_e.dwTriggerButton = FFEB_NOTRIGGER; ff_e.cAxes = 1; ff_e.rgdwAxes = ff_axes; ff_e.rglDirection = ff_dir; ff_e.cbTypeSpecificParams = sizeof ff_cf; ff_e.lpvTypeSpecificParams = &ff_cf;
	return FFDeviceCreateEffect(ff_dev, kFFEffectType_ConstantForce_ID, &ff_e, &ff_eff) == FF_OK && FFEffectStart(ff_eff, 1, 0) == FF_OK;
}
static bool logi_classic(int p) { return p == 0xc299 || p == 0xc29a || p == 0xc29b || p == 0xc24f || p == 0xc266 || p == 0xc267 || p == 0xc298 || p == 0xc294; }
static void scan(void) {
	drop(); NSSet *set = CFBridgingRelease(IOHIDManagerCopyDevices(mgr)); IOHIDDeviceRef other = NULL;
	for (id o in set) {
		IOHIDDeviceRef d = (__bridge IOHIDDeviceRef)o; int v = prop(d, CFSTR(kIOHIDVendorIDKey)), p = prop(d, CFSTR(kIOHIDProductIDKey)); bool hp = v == 0x046d && (p == 0xc262 || p == 0xc26d || p == 0xc26e), cl = v == 0x046d && logi_classic(p);
		if (hp && prop(d, CFSTR(kIOHIDMaxOutputReportSizeKey)) < 20) continue;      // the HID++ channel is a separate interface
		if (!hp && !cl) { if (v != 0x054c && v != 0x045e && prop(d, CFSTR(kIOHIDPrimaryUsagePageKey)) == 1 && FFIsForceFeedback(IOHIDDeviceGetService(d)) == FF_OK) other = d; continue; }
		if (IOHIDDeviceOpen(d, kIOHIDOptionsTypeNone) != kIOReturnSuccess) { set_status("A Logitech wheel is connected, but macOS refused access to it. Close Logitech G HUB and connect it again."); continue; }
		dev = (IOHIDDeviceRef)CFRetain(d); pid = p; NSString *nm = (__bridge NSString *)IOHIDDeviceGetProperty(d, CFSTR(kIOHIDProductKey)); strlcpy(dev_name, nm ? nm.UTF8String : "Logitech wheel", sizeof dev_name); IOHIDDeviceScheduleWithRunLoop(dev, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode); IOHIDDeviceRegisterInputReportCallback(dev, inbuf, sizeof inbuf, on_input, NULL);
		if (cl) {
			link_kind = LINK_CLASSIC; if (p == 0xc267) { uint8_t sw[1] = {0}; (void)sw; }
			IOReturn r = classic(0xf5, 0, 0, 0, 0, 0, 0); set_status(r == kIOReturnSuccess ? "%s: force feedback ready." : "%s: connected, but it did not accept a force command. Set its switch to PS3 mode and connect it again.", dev_name);
		} else { link_kind = LINK_HIDPP; uint8_t q[3] = {0x81, 0x23, 0}; hpp_wait = 1; hpp_time = CFAbsoluteTimeGetCurrent(); hpp(0, 0x01, q, 3); set_status("%s: connected, starting force feedback.", dev_name); }
		return;
	}
	if (other && open_ff(other)) { link_kind = LINK_FF; NSString *nm = (__bridge NSString *)IOHIDDeviceGetProperty(other, CFSTR(kIOHIDProductKey)); set_status("%s: force feedback ready through its own driver.", nm ? nm.UTF8String : "Wheel"); return; }
	if (@available(macOS 13.0, *)) if (GCRacingWheel.connectedRacingWheels.count) { set_status("%s: connected without force feedback. macOS has no force driver for this wheel, so steering, pedals and shifter work but the wheel does not push back.", GCRacingWheel.connectedRacingWheels.anyObject.vendorName.UTF8String ?: "Wheel"); return; }
	set_status("No force feedback wheel is connected. Supported: Logitech G25, G27, G29, G920, G923 and Driving Force GT.");
}
static void tick(CFRunLoopTimerRef t, void *ctx) {
	if (quit_flag) { sent_force = 9; want_force = 0; want_damp = 0; }
	if (atomic_exchange(&want_scan, 0)) scan();
	if (link_kind == LINK_NONE) return;
	float f = want_force, dmp = want_damp; int range = want_range; f = isfinite(f) ? fmaxf(-1, fminf(1, f)) : 0;
	if (link_kind == LINK_HIDPP) {
		if (hpp_wait == 1) { if (CFAbsoluteTimeGetCurrent() - hpp_time > 2) { set_status("%s: connected, but its force channel did not answer.", dev_name); link_kind = LINK_NONE; } return; }
		if (range != sent_range) { int r = range < 180 ? 180 : range > 900 ? 900 : range; uint8_t p[2] = {(uint8_t)(r >> 8), (uint8_t)(r & 255)}; hpp(hpp_feature, 0x61, p, 2); sent_range = range; }
		if (hpp_slot && fabsf(f - sent_force) > 0.003f) { hpp_const(f, false); sent_force = f; }
	} else if (link_kind == LINK_CLASSIC) {
		if (range != sent_range) { int r = range < 40 ? 40 : range > 900 ? 900 : range; if (pid != 0xc294 && pid != 0xc298) classic(0xf8, 0x81, r & 255, r >> 8, 0, 0, 0); sent_range = range; }
		if (fabsf(f - sent_force) > 0.007f) { int x = 128 - (int)lrintf(f * 127); classic(0x11, 0x08, (uint8_t)(x < 0 ? 0 : x > 255 ? 255 : x), 0x80, 0, 0, 0); sent_force = f; }
		if (fabsf(dmp - sent_damp) > 0.06f) { int k = (int)lrintf(fmaxf(0, fminf(1, dmp)) * 7); if (k) classic(0x21, 0x0c, (uint8_t)k, 0, (uint8_t)k, 0, 0xff); else classic(0x23, 0, 0, 0, 0, 0, 0); sent_damp = dmp; }
		int l = (int)lrintf(want_leds * 5), m = (1 << l) - 1; if (m != sent_leds && (pid == 0xc29b || pid == 0xc24f || pid == 0xc266)) { classic(0xf8, 0x12, (uint8_t)m, 0, 0, 0, 0); sent_leds = m; }
	} else if (link_kind == LINK_FF && fabsf(f - sent_force) > 0.004f) { ff_cf.lMagnitude = (LONG)(f * 10000); FFEffectSetParameters(ff_eff, &ff_e, FFEP_TYPESPECIFICPARAMS); sent_force = f; }
	if (quit_flag) { drop(); CFRunLoopStop(CFRunLoopGetCurrent()); }
}
static void on_change(void *c, IOReturn r, void *s, IOHIDDeviceRef d) { atomic_store(&want_scan, 1); }
static void run(void) {
	@autoreleasepool {
		mgr = IOHIDManagerCreate(kCFAllocatorDefault, kIOHIDOptionsTypeNone); NSArray *m = @[@{@kIOHIDDeviceUsagePageKey: @1, @kIOHIDDeviceUsageKey: @4}, @{@kIOHIDDeviceUsagePageKey: @1, @kIOHIDDeviceUsageKey: @5}, @{@kIOHIDDeviceUsagePageKey: @1, @kIOHIDDeviceUsageKey: @8}, @{@kIOHIDVendorIDKey: @0x046d, @kIOHIDProductIDKey: @0xc262}, @{@kIOHIDVendorIDKey: @0x046d, @kIOHIDProductIDKey: @0xc26d}, @{@kIOHIDVendorIDKey: @0x046d, @kIOHIDProductIDKey: @0xc26e}];
		IOHIDManagerSetDeviceMatchingMultiple(mgr, (__bridge CFArrayRef)m); IOHIDManagerRegisterDeviceMatchingCallback(mgr, on_change, NULL); IOHIDManagerRegisterDeviceRemovalCallback(mgr, on_change, NULL); IOHIDManagerScheduleWithRunLoop(mgr, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode);
		CFRunLoopTimerRef t = CFRunLoopTimerCreate(NULL, CFAbsoluteTimeGetCurrent() + .3, 0.006, 0, 0, tick, NULL); CFRunLoopAddTimer(CFRunLoopGetCurrent(), t, kCFRunLoopDefaultMode); CFRunLoopRun(); CFRelease(t); IOHIDManagerUnscheduleFromRunLoop(mgr, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode); CFRelease(mgr); mgr = NULL;
	}
}
static void trigger(int side, int mode, float start, float strength, float freq) {
	if (@available(macOS 11.3, *)) for (GCController *c in GCController.controllers) {
		if (![c.extendedGamepad isKindOfClass:GCDualSenseGamepad.class]) continue;
		GCDualSenseGamepad *g = (GCDualSenseGamepad *)c.extendedGamepad; GCDualSenseAdaptiveTrigger *t = side ? g.rightTrigger : g.leftTrigger; start = fmaxf(0, fminf(1, start)); strength = fmaxf(0, fminf(1, strength));
		if (mode == 0) [t setModeOff]; else if (mode == 1) [t setModeFeedbackWithStartPosition:start resistiveStrength:strength]; else if (mode == 2) [t setModeWeaponWithStartPosition:start endPosition:fminf(1, start + 0.2f) resistiveStrength:strength]; else [t setModeVibrationWithStartPosition:start amplitude:strength frequency:freq];
	}
}

// ---- Godot binding ----
static GDExtensionInterfaceGetProcAddress gpa; static GDExtensionClassLibraryPtr lib; static uint8_t cls[8], base[8];
static GDExtensionInterfaceStringNameNewWithLatin1Chars sname; static GDExtensionInterfaceStringNewWithUtf8Chars snew; static GDExtensionInterfaceClassdbConstructObject2 construct; static GDExtensionInterfaceObjectSetInstance set_inst; static GDExtensionVariantFromTypeConstructorFunc from_str; static GDExtensionTypeFromVariantConstructorFunc to_f, to_i; static GDExtensionPtrDestructor str_free; static GDExtensionInterfaceVariantGetType vtype;
enum { M_RESCAN, M_RANGE, M_FORCE, M_LEDS, M_TRIGGER, M_STATUS, M_COUNT };
static const struct { const char *name; int n; const char *types; } METHOD[M_COUNT] = {{"rescan", 0, ""}, {"set_range", 1, "i"}, {"set_force", 2, "ff"}, {"set_leds", 1, "f"}, {"trigger", 5, "iifff"}, {"status", 0, ""}};
static void act(int m, const double *a) {
	switch (m) { case M_RESCAN: want_scan = 1; break; case M_RANGE: want_range = (int)a[0]; break; case M_FORCE: want_force = (float)a[0]; want_damp = (float)a[1]; break; case M_LEDS: want_leds = (float)fmax(0, fmin(1, a[0])); break; case M_TRIGGER: trigger((int)a[0], (int)a[1], (float)a[2], (float)a[3], (float)a[4]); break; }
}
static void make_status(void *s) { char b[320]; [status_lock lock]; strlcpy(b, status_text, sizeof b); [status_lock unlock]; snew(s, b); }
static double num(GDExtensionConstVariantPtr v) { if (vtype(v) == GDEXTENSION_VARIANT_TYPE_FLOAT) { double d; to_f(&d, (GDExtensionVariantPtr)v); return d; } if (vtype(v) == GDEXTENSION_VARIANT_TYPE_INT) { int64_t i; to_i(&i, (GDExtensionVariantPtr)v); return (double)i; } return 0; }
static void call(void *ud, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args, GDExtensionInt n, GDExtensionVariantPtr ret, GDExtensionCallError *err) {
	int m = (int)(intptr_t)ud; double a[5] = {0}; if (n < METHOD[m].n) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; err->expected = METHOD[m].n; return; }
	for (int i = 0; i < METHOD[m].n; i++) a[i] = num(args[i]);
	if (m == M_STATUS) { uint8_t s[8]; make_status(s); from_str(ret, s); str_free(s); } else act(m, a);
	err->error = GDEXTENSION_CALL_OK;
}
static void pcall(void *ud, GDExtensionClassInstancePtr self, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
	int m = (int)(intptr_t)ud; double a[5] = {0}; for (int i = 0; i < METHOD[m].n; i++) a[i] = METHOD[m].types[i] == 'i' ? (double)*(const int64_t *)args[i] : *(const double *)args[i];
	if (m == M_STATUS) { str_free(ret); make_status(ret); } else act(m, a);
}
static GDExtensionObjectPtr create(void *ud, GDExtensionBool notify) { GDExtensionObjectPtr o = construct(base); set_inst(o, cls, (GDExtensionClassInstancePtr)1); return o; }
static void destroy(void *ud, GDExtensionClassInstancePtr i) {}
static void init_level(void *u, GDExtensionInitializationLevel l) {
	if (l != GDEXTENSION_INITIALIZATION_SCENE) return;
	sname(cls, "WheelForce", 0); sname(base, "Object", 0); GDExtensionClassCreationInfo4 ci = {0}; ci.is_exposed = 1; ci.is_runtime = 0; ci.create_instance_func = create; ci.free_instance_func = destroy;
	((GDExtensionInterfaceClassdbRegisterExtensionClass4)gpa("classdb_register_extension_class4"))(lib, cls, base, &ci);
	static uint8_t empty[8], emptys[8], names[M_COUNT][8]; sname(empty, "", 0); snew(emptys, "");
	for (int m = 0; m < M_COUNT; m++) {
		GDExtensionPropertyInfo pi[5]; GDExtensionClassMethodArgumentMetadata md[5] = {0}; for (int i = 0; i < 5; i++) pi[i] = (GDExtensionPropertyInfo){i < METHOD[m].n && METHOD[m].types[i] == 'i' ? GDEXTENSION_VARIANT_TYPE_INT : GDEXTENSION_VARIANT_TYPE_FLOAT, empty, empty, 0, emptys, 6};
		GDExtensionPropertyInfo ri = {GDEXTENSION_VARIANT_TYPE_STRING, empty, empty, 0, emptys, 6}; sname(names[m], METHOD[m].name, 0); GDExtensionClassMethodInfo mi = {0}; mi.name = names[m]; mi.method_userdata = (void *)(intptr_t)m; mi.call_func = call; mi.ptrcall_func = pcall; mi.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL; mi.has_return_value = m == M_STATUS; mi.return_value_info = &ri; mi.argument_count = METHOD[m].n; mi.arguments_info = pi; mi.arguments_metadata = md;
		((GDExtensionInterfaceClassdbRegisterExtensionClassMethod)gpa("classdb_register_extension_class_method"))(lib, cls, &mi);
	}
	status_lock = [NSLock new]; thread = [[NSThread alloc] initWithBlock:^{ run(); }]; thread.name = @"WheelForce"; thread.qualityOfService = NSQualityOfServiceUserInteractive; [thread start];
}
static void deinit_level(void *u, GDExtensionInitializationLevel l) {
	if (l != GDEXTENSION_INITIALIZATION_SCENE) return;
	quit_flag = 1; for (int i = 0; i < 100 && !thread.finished; i++) usleep(5000);      // leaves the wheel slack
	((GDExtensionInterfaceClassdbUnregisterExtensionClass)gpa("classdb_unregister_extension_class"))(lib, cls);
}
__attribute__((visibility("default"))) GDExtensionBool wheelforce_init(GDExtensionInterfaceGetProcAddress g, GDExtensionClassLibraryPtr l, GDExtensionInitialization *i) {
	gpa = g; lib = l; sname = (void *)g("string_name_new_with_latin1_chars"); snew = (void *)g("string_new_with_utf8_chars"); construct = (void *)g("classdb_construct_object2"); set_inst = (void *)g("object_set_instance"); vtype = (void *)g("variant_get_type");
	from_str = ((GDExtensionInterfaceGetVariantFromTypeConstructor)g("get_variant_from_type_constructor"))(GDEXTENSION_VARIANT_TYPE_STRING); to_f = ((GDExtensionInterfaceGetVariantToTypeConstructor)g("get_variant_to_type_constructor"))(GDEXTENSION_VARIANT_TYPE_FLOAT); to_i = ((GDExtensionInterfaceGetVariantToTypeConstructor)g("get_variant_to_type_constructor"))(GDEXTENSION_VARIANT_TYPE_INT); str_free = ((GDExtensionInterfaceVariantGetPtrDestructor)g("variant_get_ptr_destructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
	i->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE; i->initialize = init_level; i->deinitialize = deinit_level; return 1;
}
