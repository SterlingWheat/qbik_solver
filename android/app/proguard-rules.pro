# Ignorar advertencias de las clases de GPU de TensorFlow Lite que no se usan
-dontwarn org.tensorflow.lite.gpu.**

# Evitar que R8 ofusque o destruya el núcleo de TensorFlow Lite
-keep class org.tensorflow.lite.** { *; }