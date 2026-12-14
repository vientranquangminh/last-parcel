-keep class com.lastparcel.app.BuildConfig { *; }

# Room resolves WorkManager's generated database by name and invokes its no-arg constructor.
-keep class androidx.work.impl.WorkDatabase_Impl {
    public <init>();
}
