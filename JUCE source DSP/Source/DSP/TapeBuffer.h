#pragma once
#include <JuceHeader.h>
#include <vector>

#define MAX_DELAY_TIME_S 5.0f

struct StereoSample {
    float L = 0.0f;
    float R = 0.0f;
};

/*
This class contains the delay memory (like in analog tape delay)
it allows to write in the current sample and to read 'from the past'
in the present moment (now = earlier + delay)
*/
class TapeBuffer {
public:
    TapeBuffer() {};
    ~TapeBuffer() {};

    void prepare(double sampleRate) {
        // Calculate the minimum 'power of two' that can contain the max delay samples
        int minSamples = static_cast<int>(MAX_DELAY_TIME_S * sampleRate);
        int powerOfTwo = 1;
        while (powerOfTwo < minSamples + 4) { // +4 as a safeguard
            powerOfTwo <<= 1;
        }

        // Allocate memory
        bufferL.assign(powerOfTwo, 0.0f);
        bufferR.assign(powerOfTwo, 0.0f);

        bufferMask = powerOfTwo - 1;
        writeIndex = 0;
    }

    void clearBuffers()
    {
        std::fill(bufferL.begin(), bufferL.end(), 0.0f);
        std::fill(bufferR.begin(), bufferR.end(), 0.0f);
    }

    void writeSample(float inL, float inR) {
        bufferL[writeIndex] = inL;
        bufferR[writeIndex] = inR;
    }

    StereoSample readStereoSample(float delayInSamples) const {
        // frational delay: since the delay time in samples might not be an integer multiple of the sample period 1/44,100...
        // we use interpolation with near samples to increase precision in the sample values
        int delayInt = static_cast<int>(delayInSamples);
        float fraction = delayInSamples - delayInt;

        int size = bufferMask + 1; // used to calculate indexes in a circular buffer (highly optimized)

        // Hermite 4-Point interpolation
        int idx0 = (writeIndex - delayInt + size + 1) & bufferMask;
        int idx1 = (writeIndex - delayInt + size    ) & bufferMask;
        int idx2 = (writeIndex - delayInt + size - 1) & bufferMask;
        int idx3 = (writeIndex - delayInt + size - 2) & bufferMask;

        StereoSample out;

        // LEFT CHANNEL INTERPOLATION
        float y0L = bufferL[idx0];
        float y1L = bufferL[idx1];
        float y2L = bufferL[idx2];
        float y3L = bufferL[idx3];

        // Optimized coefficients
        float c0L = y1L;
        float c1L = 0.5f * (y2L - y0L);
        float c2L = y0L - 2.5f * y1L + 2.0f * y2L - 0.5f * y3L;
        float c3L = 1.5f * (y1L - y2L) + 0.5f * (y3L - y0L);

        // optimized polinomial resolution. Avoids using pow() 
        out.L = c0L + fraction * (c1L + fraction * (c2L + fraction * c3L));

        // repeat for channel R
        float y0R = bufferR[idx0];
        float y1R = bufferR[idx1];
        float y2R = bufferR[idx2];
        float y3R = bufferR[idx3];

        float c0R = y1R;
        float c1R = 0.5f * (y2R - y0R);
        float c2R = y0R - 2.5f * y1R + 2.0f * y2R - 0.5f * y3R;
        float c3R = 1.5f * (y1R - y2R) + 0.5f * (y3R - y0R);

        out.R = c0R + fraction * (c1R + fraction * (c2R + fraction * c3R));

        return out;
    }

    float readMonoSample(int channel, float delayInSamples) const {
        const auto& buffer = channel == 0 ? bufferL : bufferR;

        int delayInt = static_cast<int>(delayInSamples);
        float fraction = delayInSamples - delayInt;

        int size = bufferMask + 1;

        // Hermite 4-Point interpolation
        int idx0 = (writeIndex - delayInt + 1 + size) & bufferMask;
        int idx1 = (writeIndex - delayInt + size) & bufferMask;
        int idx2 = (writeIndex - delayInt - 1 + size) & bufferMask;
        int idx3 = (writeIndex - delayInt - 2 + size) & bufferMask;

        // LEFT CHANNEL INTERPOLATION
        float y0L = buffer[idx0];
        float y1L = buffer[idx1];
        float y2L = buffer[idx2];
        float y3L = buffer[idx3];

        // Optimized coefficients
        float c0L = y1L;
        float c1L = 0.5f * (y2L - y0L);
        float c2L = y0L - 2.5f * y1L + 2.0f * y2L - 0.5f * y3L;
        float c3L = 1.5f * (y1L - y2L) + 0.5f * (y3L - y0L);

        // optimized polinomial resolution. Avoids using pow()
        return c0L + fraction * (c1L + fraction * (c2L + fraction * c3L));
    }

    void advancePointer() {
        writeIndex = (writeIndex + 1) & bufferMask;
    }

private:
    std::vector<float> bufferL;
    std::vector<float> bufferR;
    int writeIndex = 0;
    int bufferMask = 0;

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(TapeBuffer)
};