#import "../src/rec.m"
#import <AVFoundation/AVFoundation.h>
static OSStatus tone(void *ref, AudioUnitRenderActionFlags *fl, const AudioTimeStamp *t, UInt32 b, UInt32 n, AudioBufferList *l) {
    static uint64_t k; for (UInt32 i = 0; i < n; i++, k++) ((int16_t *)l->mBuffers[0].mData)[i] = 8000 * sin(2 * M_PI * 440 * k / 48000.0); return 0; }
static double level(NSURL *u, double hz, double *secs) {
    AVAudioFile *f = [[AVAudioFile alloc] initForReading:u error:nil]; AVAudioPCMBuffer *b = [[AVAudioPCMBuffer alloc] initWithPCMFormat:f.processingFormat frameCapacity:(AVAudioFrameCount)f.length];
    [f readIntoBuffer:b error:nil]; *secs = f.length / f.processingFormat.sampleRate; double c = 0, s = 0; int n = b.frameLength;
    double r = f.processingFormat.sampleRate; int a = n / 4, e = a + (int)r; for (int i = a; i < e; i++) { double v = b.floatChannelData[0][i]; c += v * cos(2 * M_PI * hz * i / r); s += v * sin(2 * M_PI * hz * i / r); }
    return 2 * sqrt(c * c + s * s) / (e - a) * 32768; }
int main(void) { @autoreleasepool {
    int bad = 0; double mr[] = { 48000, 24000 };
    for (int round = 0; round < 2; round++) {
        NSArray *old = [NSFileManager.defaultManager contentsOfDirectoryAtURL:dir(@"Calls") includingPropertiesForKeys:nil options:0 error:nil]; for (NSURL *u in old) [NSFileManager.defaultManager removeItemAtURL:u error:nil];
        opts[OptRecord] = YES; idle = 0;
        AudioStreamBasicDescription f = { 48000, kAudioFormatLinearPCM, kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked, 2, 1, 2, 1, 16, 0 };
        units[0].call = (AURenderCallbackStruct){ tone, NULL }; units[0].play = f; f.mSampleRate = mr[round]; units[0].take = f;
        int16_t buf[480]; uint64_t k = 0; int mn = mr[round] / 100;
        for (int i = 0; i < 500; i++) {
            AudioBufferList l = { 1, { { 1, sizeof(buf), buf } } }; AudioUnitRenderActionFlags fl = 0; played(&units[0], &fl, NULL, 0, 480, &l);
            for (int j = 0; j < mn; j++, k++) buf[j] = 6000 * sin(2 * M_PI * 1000 * k / mr[round]);
            l.mBuffers[0].mDataByteSize = mn * 2; atomic_store(&micRate, mr[round]); push(&mic, &l, mn, &units[0].take, NO);
            if (i % 25 == 24) tick();
        }
        for (int i = 0; i < 14; i++) tick();
        NSArray<NSURL *> *all = [NSFileManager.defaultManager contentsOfDirectoryAtURL:dir(@"Calls") includingPropertiesForKeys:nil options:0 error:nil];
        double secs = 0, a = all.count ? level(all[0], 440, &secs) : 0, b = all.count ? level(all[0], 1000, &secs) : 0;
        printf("mic %.0f: files %lu, %.2f s, far 440 Hz %.0f of 8000, mic 1000 Hz %.0f of 6000\n", mr[round], all.count, secs, a, b);
        bad += !(all.count == 1 && secs > 4.6 && secs < 5.2 && fabs(a - 8000) < 800 && fabs(b - 6000) < 800);
        sleep(1);
    }
    return bad; } }
