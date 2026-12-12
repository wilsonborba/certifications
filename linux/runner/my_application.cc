#include "my_application.h"
#include "study_link_broker.h"

#include <flutter_linux/flutter_linux.h>
#include <unistd.h>
#include <sys/stat.h>
#include <cstdlib>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  GtkWindow* window;
  FlMethodChannel* study_channel;
  StudyLinkBroker* study_broker;
  gchar* pending_study;
  gboolean study_ready;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// The updater commits replacement only after a real rendered Flutter frame.
// This descriptor is inherited solely from our private installation worker.
static void update_first_frame(FlView*, gpointer data) {
  int* descriptor = static_cast<int*>(data);
  if (*descriptor >= 0) {
    const char ready = 'R';
    ssize_t ignored = write(*descriptor, &ready, 1);
    (void)ignored;
    close(*descriptor);
    *descriptor = -1;
  }
}

static void receive_study(const gchar* uri, gpointer data) {
  MyApplication* self = MY_APPLICATION(data);
  if (!study_link_valid(uri)) return;
  if (self->study_ready && self->study_channel != nullptr) {
    g_autoptr(FlValue) value = fl_value_new_string(uri);
    fl_method_channel_invoke_method(self->study_channel, "openStudy", value,
                                   nullptr, nullptr, nullptr);
  } else {
    g_free(self->pending_study);
    self->pending_study = g_strdup(uri);
  }
  if (self->window != nullptr) gtk_window_present(self->window);
}

static void study_method(FlMethodChannel*, FlMethodCall* call, gpointer data) {
  MyApplication* self = MY_APPLICATION(data);
  if (g_strcmp0(fl_method_call_get_name(call), "ready") == 0) {
    self->study_ready = TRUE;
    g_autoptr(FlValue) value = self->pending_study == nullptr
        ? fl_value_new_null() : fl_value_new_string(self->pending_study);
    fl_method_call_respond_success(call, value, nullptr);
    g_clear_pointer(&self->pending_study, g_free);
  } else {
    fl_method_call_respond_not_implemented(call, nullptr);
  }
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));

  self->window = window;

  // Use a header bar when running in GNOME as this is the common style used
  // by applications and is the setup most users will be using (e.g. Ubuntu
  // desktop).
  // If running on X and not using GNOME then just use a traditional title bar
  // in case the window manager does more exotic layout, e.g. tiling.
  // If running on Wayland assume the header bar will work (may need changing
  // if future cases occur).
  gboolean use_header_bar = TRUE;
#ifdef GDK_WINDOWING_X11
  GdkScreen* screen = gtk_window_get_screen(window);
  if (GDK_IS_X11_SCREEN(screen)) {
    const gchar* wm_name = gdk_x11_screen_get_window_manager_name(screen);
    if (g_strcmp0(wm_name, "GNOME Shell") != 0) {
      use_header_bar = FALSE;
    }
  }
#endif
  if (use_header_bar) {
    GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
    gtk_widget_show(GTK_WIDGET(header_bar));
    gtk_header_bar_set_title(header_bar, "Certifications");
    gtk_header_bar_set_show_close_button(header_bar, TRUE);
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
  } else {
    gtk_window_set_title(window, "Certifications");
  }

  gtk_window_set_default_size(window, 1280, 720);
  gtk_widget_show(GTK_WIDGET(window));

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  const char* ready_env = g_getenv("CERTIFICATIONS_UPDATE_READY_FD");
  if (ready_env != nullptr) {
    char* end = nullptr;
    long value = strtol(ready_env, &end, 10);
    struct stat info;
    if (end != ready_env && *end == '\0' && value >= 3 && value <= G_MAXINT &&
        fstat(static_cast<int>(value), &info) == 0 && S_ISFIFO(info.st_mode)) {
      int* descriptor = g_new(int, 1);
      *descriptor = static_cast<int>(value);
      g_signal_connect_data(view, "first-frame", G_CALLBACK(update_first_frame),
                            descriptor, [](gpointer data, GClosure*) {
                              int* fd = static_cast<int*>(data);
                              if (*fd >= 0) close(*fd);
                              g_free(fd);
                            }, static_cast<GConnectFlags>(0));
    }
    g_unsetenv("CERTIFICATIONS_UPDATE_READY_FD");
  }
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->study_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "com.asodya.certifications/study_links", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(self->study_channel, study_method,
                                            self, nullptr);
  self->study_broker = study_link_broker_new(receive_study, self);

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application, gchar*** arguments, int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  const gchar* uri = (*arguments)[1];
  if (uri != nullptr) {
    if ((*arguments)[2] != nullptr || !study_link_valid(uri)) {
      *exit_status = 1;
      return TRUE;
    }
    const int forwarded = study_link_forward(uri);
    if (forwarded != 0) {
      *exit_status = forwarded == 1 ? 0 : 1;
      return TRUE;
    }
    self->pending_study = g_strdup(uri);
  }

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
     g_warning("Failed to register: %s", error->message);
     *exit_status = 1;
     return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  //MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  //MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  study_link_broker_free(self->study_broker);
  self->study_broker = nullptr;
  g_clear_object(&self->study_channel);
  g_clear_pointer(&self->pending_study, g_free);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line = my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID,
                                     "flags", G_APPLICATION_NON_UNIQUE,
                                     nullptr));
}
