// Reads a video as small JPEG pictures, one after the other. Each platform uses
// its own decoder. Errors go to playmaker_video_error().
#pragma once
#include "video.h"
// Up to [seconds] from [from] on, no larger than [side] either way, upright.
PLAYMAKER_API void* playmaker_read_open(const char* path, int side, double from, double seconds);
// The length of the whole video in seconds, or 0 when it is not known.
PLAYMAKER_API double playmaker_read_length(void* clip);
// 1 with a picture that stays valid until the next call, 0 at the end, -1 when it failed.
PLAYMAKER_API int playmaker_read_next(void* clip, const uint8_t** jpeg, int* size, double* time);
PLAYMAKER_API void playmaker_read_close(void* clip);
void playmaker_video_fail(const char* why);
