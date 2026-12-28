# ONNX Runtime 由 JNI 反射存取 Java 類別，R8 不能更名或移除。
-keep class ai.onnxruntime.** { *; }
