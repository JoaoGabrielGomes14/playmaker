// Makes and reads the QR codes that carry plays from screen to camera, and
// brings the pictures of a computer's webcam. Nothing is ever stored.
#pragma once
#include <stddef.h>
#include <stdint.h>
#if defined(_WIN32)
#define PLAYMAKER_API extern "C" __declspec(dllexport)
#else
#define PLAYMAKER_API extern "C" __attribute__((visibility("default")))
#endif
// One byte for each module, 1 when dark, into 177 * 177 bytes. Gives the
// length of a side, or 0 when the data does not fit. [level] is 0 to 3 for L,
// M, Q and H. [version] is the smallest to use, 1 to 40.
PLAYMAKER_API int playmaker_code_make(const uint8_t* data, int size, int level, int version,
                                      uint8_t* out);
// The bytes of the code in a grey picture. Gives their number, or 0 when there
// is none that can be read.
PLAYMAKER_API int playmaker_code_read(const uint8_t* grey, int width, int height, int stride,
                                      uint8_t* out, int room);

// A webcam. All of this is for computers; phones have their own camera code.
PLAYMAKER_API int playmaker_camera_count();
// Returns at once. The camera starts on a thread of its own.
PLAYMAKER_API void* playmaker_camera_open(int which);
// 0 while it starts, 1 when pictures come, -1 when there is none and -2
// when it is taken away or another program has it, and -3 when the system does
// not allow it.
PLAYMAKER_API int playmaker_camera_state(void* camera);
// The bytes of the next code that was seen, or 0.
PLAYMAKER_API int playmaker_camera_code(void* camera, uint8_t* out, int room);
// The latest picture as RGBA, mirrored, no larger than 640 * 640. Gives
// width << 16 | height, or 0 when there is no new one. [out] holds 640 * 640 * 4.
PLAYMAKER_API int playmaker_camera_view(void* camera, uint8_t* out);
PLAYMAKER_API void playmaker_camera_close(void* camera);
