// Lets the camera code in Scanner.kt read a picture where it is.
#include <jni.h>

#include "scan.h"

extern "C" JNIEXPORT jbyteArray JNICALL Java_org_playmaker_Scanner_read(JNIEnv* env, jobject,
                                                                        jobject grey, jint width,
                                                                        jint height, jint stride) {
  const auto* data = static_cast<const uint8_t*>(env->GetDirectBufferAddress(grey));
  // The last line may end with the picture.
  if (!data || env->GetDirectBufferCapacity(grey) < jlong(stride) * (height - 1) + width)
    return nullptr;
  uint8_t out[2953];
  const int size = playmaker_code_read(data, width, height, stride, out, sizeof out);
  if (size == 0) return nullptr;
  jbyteArray code = env->NewByteArray(size);
  if (code) env->SetByteArrayRegion(code, 0, size, reinterpret_cast<const jbyte*>(out));
  return code;
}
