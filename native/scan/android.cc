// Lets Scanner.kt read and shrink a picture of the camera where it is.
#include <jni.h>

#include "scan.h"
#include "view.h"

namespace {
const uint8_t* at(JNIEnv* env, jobject buffer, jlong needed) {
  if (env->GetDirectBufferCapacity(buffer) < needed) return nullptr;
  return static_cast<const uint8_t*>(env->GetDirectBufferAddress(buffer));
}

jbyteArray give(JNIEnv* env, const uint8_t* data, size_t size) {
  jbyteArray out = env->NewByteArray(jsize(size));
  if (out) env->SetByteArrayRegion(out, 0, jsize(size), reinterpret_cast<const jbyte*>(data));
  return out;
}
}  // namespace

extern "C" JNIEXPORT jbyteArray JNICALL Java_org_playmaker_Scanner_read(JNIEnv* env, jobject,
                                                                        jobject grey, jint width,
                                                                        jint height, jint stride) {
  // The last line may end with the picture.
  const uint8_t* data = at(env, grey, jlong(stride) * (height - 1) + width);
  if (!data) return nullptr;
  uint8_t out[2953];
  const int size = playmaker_code_read(data, width, height, stride, out, sizeof out);
  return size == 0 ? nullptr : give(env, out, size_t(size));
}

extern "C" JNIEXPORT jbyteArray JNICALL Java_org_playmaker_Scanner_view(
    JNIEnv* env, jobject, jobject y, jobject u, jobject v, jint width, jint height, jint stride,
    jint step, jint pixel, jint turn, jboolean mirror) {
  const jlong color = jlong(step) * (height / 2 - 1) + jlong(pixel) * (width / 2 - 1) + 1;
  const Yuv picture = {at(env, y, jlong(stride) * (height - 1) + width), at(env, u, color),
                       at(env, v, color), width, height, stride, step, pixel};
  if (!picture.y || !picture.u || !picture.v) return nullptr;
  std::vector<uint8_t> out;
  int w = 0, h = 0;
  playmaker_view(picture, 640, turn, mirror, out, w, h);
  return give(env, out.data(), out.size());
}
