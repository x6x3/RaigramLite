#import "lite.h"
#import <AudioToolbox/AudioToolbox.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <mach/mach.h>
#import <stdatomic.h>

#define RING (1 << 18)
struct ring { int16_t data[RING]; _Atomic uint64_t in, out; };
static struct ring far, mic;

struct unit { AudioUnit unit; AURenderCallbackStruct call; AudioStreamBasicDescription play, take; };
static struct unit units[4];
static _Atomic int next;
static _Atomic double farRate, micRate;

static void push(struct ring *r, const AudioBufferList *list, UInt32 frames, const AudioStreamBasicDescription *f, BOOL quiet) {
    uint64_t in = atomic_load(&r->in);
    if (!list || !list->mNumberBuffers || in + frames - atomic_load(&r->out) > RING) return;
    const AudioBuffer *b = list->mBuffers;
    BOOL real = f->mFormatFlags & kAudioFormatFlagIsFloat;
    UInt32 step = MAX(1, b->mNumberChannels), size = real ? 4 : 2;
    if (!b->mData || f->mBitsPerChannel != size * 8 || b->mDataByteSize < frames * step * size) return;
    for (UInt32 i = 0; i < frames; i++) {
        int16_t v = 0;
        if (!quiet) v = real ? (int16_t)(fmaxf(-1, fminf(1, ((float *)b->mData)[i * step])) * 32767) : ((int16_t *)b->mData)[i * step];
        r->data[(in + i) & (RING - 1)] = v;
    }
    atomic_store(&r->in, in + frames);
}

static struct unit *find(AudioUnit unit) {
    for (int i = 0; i < 4; i++) if (units[i].unit == unit) return units + i;
    return NULL;
}

static OSStatus played(void *ref, AudioUnitRenderActionFlags *flags, const AudioTimeStamp *time, UInt32 bus, UInt32 frames, AudioBufferList *list) {
    struct unit *u = ref;
    OSStatus status = u->call.inputProc(u->call.inputProcRefCon, flags, time, bus, frames, list);
    if (status == noErr && opts[OptRecord]) {
        atomic_store(&farRate, u->play.mSampleRate);
        push(&far, list, frames, &u->play, *flags & kAudioUnitRenderAction_OutputIsSilence);
    }
    return status;
}

static OSStatus rendered(AudioUnit unit, AudioUnitRenderActionFlags *flags, const AudioTimeStamp *time, UInt32 bus, UInt32 frames, AudioBufferList *list) {
    OSStatus status = AudioUnitRender(unit, flags, time, bus, frames, list);
    struct unit *u = status == noErr && bus == 1 && opts[OptRecord] ? find(unit) : NULL;
    if (u) {
        atomic_store(&micRate, u->take.mSampleRate);
        push(&mic, list, frames, &u->take, NO);
    }
    return status;
}

static BOOL voice(AudioUnit unit) {
    AudioComponentDescription d = { 0 };
    return !AudioComponentGetDescription(AudioComponentInstanceGetComponent(unit), &d) && d.componentSubType == kAudioUnitSubType_VoiceProcessingIO;
}

static void beat(void);

static OSStatus property(AudioUnit unit, AudioUnitPropertyID key, AudioUnitScope scope, AudioUnitElement bus, const void *data, UInt32 size) {
    if (key == kAudioUnitProperty_SetRenderCallback && data && size == sizeof(AURenderCallbackStruct) && ((AURenderCallbackStruct *)data)->inputProc && voice(unit)) {
        struct unit *u = find(unit) ?: units + atomic_fetch_add(&next, 1) % 4;
        u->call = *(AURenderCallbackStruct *)data;
        u->unit = unit;
        AURenderCallbackStruct mine = { played, u };
        beat();
        return AudioUnitSetProperty(unit, key, scope, bus, &mine, size);
    }
    if (key == kAudioUnitProperty_StreamFormat && data && size >= sizeof(AudioStreamBasicDescription)) {
        struct unit *u = find(unit);
        if (u && scope == kAudioUnitScope_Input && bus == 0) u->play = *(AudioStreamBasicDescription *)data;
        if (u && scope == kAudioUnitScope_Output && bus == 1) u->take = *(AudioStreamBasicDescription *)data;
    }
    return AudioUnitSetProperty(unit, key, scope, bus, data, size);
}

static ExtAudioFileRef file;
static double rate, carry;
static int idle;

static void stop(void) {
    if (file) ExtAudioFileDispose(file);
    file = NULL;
}

static void start(void) {
    NSDateFormatter *format = [NSDateFormatter new];
    format.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    format.dateFormat = @"yyyy-MM-dd HH.mm.ss";
    NSURL *url = [dir(@"Calls") URLByAppendingPathComponent:[NSString stringWithFormat:@"Call %@.m4a", [format stringFromDate:NSDate.date]]];
    AudioStreamBasicDescription aac = { .mSampleRate = rate, .mFormatID = kAudioFormatMPEG4AAC, .mChannelsPerFrame = 1 };
    AudioStreamBasicDescription pcm = { rate, kAudioFormatLinearPCM, kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked, 2, 1, 2, 1, 16, 0 };
    if (ExtAudioFileCreateWithURL((__bridge CFURLRef)url, kAudioFileM4AType, &aac, NULL, 0, &file)) { file = NULL; return; }
    if (ExtAudioFileSetProperty(file, kExtAudioFileProperty_ClientDataFormat, sizeof(pcm), &pcm)) stop();
}

static void drain(BOOL all) {
    uint64_t have = atomic_load(&far.in) - atomic_load(&far.out);
    uint64_t hold = all ? 0 : (uint64_t)(rate / 5);
    uint64_t count = have > hold ? have - hold : 0;
    double ratio = atomic_load(&micRate) > 0 ? atomic_load(&micRate) / rate : 1;
    while (count) {
        int16_t mix[4096];
        UInt32 n = (UInt32)MIN(count, 4096);
        uint64_t f = atomic_load(&far.out), m = atomic_load(&mic.out), end = atomic_load(&mic.in);
        for (UInt32 i = 0; i < n; i++) {
            uint64_t at = m + (uint64_t)(carry + i * ratio);
            int v = far.data[(f + i) & (RING - 1)] + (at < end ? mic.data[at & (RING - 1)] : 0);
            mix[i] = (int16_t)MAX(-32768, MIN(32767, v));
        }
        double used = carry + n * ratio;
        carry = used - floor(used);
        atomic_store(&far.out, f + n);
        atomic_store(&mic.out, MIN(end, m + (uint64_t)used));
        AudioBufferList list = { 1, { { 1, n * 2, mix } } };
        if (file) ExtAudioFileWrite(file, n, &list);
        count -= n;
    }
    uint64_t in = atomic_load(&mic.in), limit = (uint64_t)(rate * ratio);
    if (in - atomic_load(&mic.out) > limit) atomic_store(&mic.out, in - limit / 5);
}

static void tick(void) {
    static uint64_t last;
    uint64_t in = atomic_load(&far.in);
    idle = in == last ? idle + 1 : 0;
    last = in;
    double now = atomic_load(&farRate);
    if (file && (!opts[OptRecord] || idle >= 12 || now != rate)) {
        drain(YES);
        stop();
    }
    if (!file && opts[OptRecord] && !idle && now > 0) {
        rate = now;
        carry = 0;
        atomic_store(&mic.out, atomic_load(&mic.in));
        start();
    }
    if (file) drain(NO);
    else atomic_store(&far.out, atomic_load(&far.in));
}

static void beat(void) {
    static dispatch_source_t timer;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_queue_create("raigram.lite.calls", NULL));
        dispatch_source_set_timer(timer, DISPATCH_TIME_NOW, NSEC_PER_SEC / 4, NSEC_PER_SEC / 20);
        dispatch_source_set_event_handler(timer, ^{ tick(); });
        dispatch_resume(timer);
    });
}

static void patch(void **slot, void *to) {
    vm_address_t page = (vm_address_t)slot & ~(vm_page_size - 1);
    vm_region_basic_info_data_64_t info;
    vm_address_t at = page;
    vm_size_t size = 0;
    mach_msg_type_number_t count = VM_REGION_BASIC_INFO_COUNT_64;
    mach_port_t object;
    if (vm_region_64(mach_task_self(), &at, &size, VM_REGION_BASIC_INFO_64, (vm_region_info_t)&info, &count, &object)) return;
    if (!(info.protection & VM_PROT_WRITE) && vm_protect(mach_task_self(), page, vm_page_size, NO, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY)) return;
    *slot = to;
    if (!(info.protection & VM_PROT_WRITE)) vm_protect(mach_task_self(), page, vm_page_size, NO, info.protection);
}

static void image(const struct mach_header *header, intptr_t slide) {
    Dl_info info;
    static char app[1024];
    if (!app[0]) strlcpy(app, NSBundle.mainBundle.bundlePath.UTF8String ?: "", sizeof(app));
    if (header->magic != MH_MAGIC_64 || !dladdr(header, &info) || !info.dli_fname || !app[0]) return;
    const char *path = info.dli_fname, *name = app;
    if (!strncmp(path, "/private", 8)) path += 8;
    if (!strncmp(name, "/private", 8)) name += 8;
    if (strncmp(path, name, strlen(name))) return;
    void *from[] = { (void *)AudioUnitSetProperty, (void *)AudioUnitRender }, *to[] = { (void *)property, (void *)rendered };
    const struct load_command *cmd = (void *)((const struct mach_header_64 *)header + 1);
    for (uint32_t i = 0; i < header->ncmds; i++, cmd = (void *)((char *)cmd + cmd->cmdsize)) {
        if (cmd->cmd != LC_SEGMENT_64) continue;
        const struct segment_command_64 *seg = (void *)cmd;
        const struct section_64 *sec = (void *)(seg + 1);
        for (uint32_t s = 0; s < seg->nsects; s++, sec++) {
            uint32_t type = sec->flags & SECTION_TYPE;
            if (type != S_NON_LAZY_SYMBOL_POINTERS && type != S_LAZY_SYMBOL_POINTERS) continue;
            void **slot = (void **)(sec->addr + slide);
            for (uint64_t k = 0; k < sec->size / sizeof(void *); k++)
                for (int j = 0; j < 2; j++) if (slot[k] == from[j]) patch(slot + k, to[j]);
        }
    }
}

void recStart(void) {
    _dyld_register_func_for_add_image(image);
}
