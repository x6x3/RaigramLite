#import <AudioToolbox/AudioToolbox.h>
#import <Foundation/Foundation.h>
#import <dlfcn.h>
static OSStatus mine(void *r, AudioUnitRenderActionFlags *f, const AudioTimeStamp *t, UInt32 b, UInt32 n, AudioBufferList *l) { return 0; }
static OSStatus put(OSType type) {
    AudioComponentDescription d = { kAudioUnitType_Output, type, kAudioUnitManufacturer_Apple, 0, 0 }; AudioUnit u = NULL;
    OSStatus made = AudioComponentInstanceNew(AudioComponentFindNext(NULL, &d), &u); AURenderCallbackStruct c = { mine, (void *)7 };
    return made ?: AudioUnitSetProperty(u, kAudioUnitProperty_SetRenderCallback, kAudioUnitScope_Input, 0, &c, sizeof(c)); }
int main(int c, char **v) { @autoreleasepool {
    void *set = dlsym(RTLD_DEFAULT, "AudioUnitSetProperty"), *ren = dlsym(RTLD_DEFAULT, "AudioUnitRender");
    void *(*volatile now)(int) = NULL; (void)now;
    int same = (void *)AudioUnitSetProperty == set && (void *)AudioUnitRender == ren;
    void *h = dlopen(v[1], RTLD_NOW); if (!h) { puts(dlerror()); return 1; } ((void (*)(void))dlsym(h, "recStart"))(); int (*used)(void) = dlsym(h, "used");
    int hooked = (void *)AudioUnitSetProperty != set && (void *)AudioUnitRender != ren;
    OSStatus m = put(kAudioUnitSubType_HALOutput); int a = used(); OSStatus k = put(kAudioUnitSubType_VoiceProcessingIO); int b = used();
    printf("plain before %d, hooked after %d, music status %d wrapped %d, call status %d wrapped %d\n", same, hooked, m, a, k, b);
    return !(same && hooked && !m && !a && !k && b == 1); } }
