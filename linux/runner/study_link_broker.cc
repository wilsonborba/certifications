#include "study_link_broker.h"
#include <cstring>

namespace {
constexpr char kName[] = "com.asodya.certifications.PreparedStudy";
constexpr char kPath[] = "/com/asodya/certifications/PreparedStudy";
constexpr char kInterface[] = "com.asodya.certifications.PreparedStudy";
constexpr char kXml[] =
    "<node><interface name='com.asodya.certifications.PreparedStudy'>"
    "<method name='Open'><arg type='s' direction='in'/>"
    "<arg type='b' direction='out'/></method></interface></node>";
}

struct StudyLinkBroker {
  GDBusConnection* connection = nullptr;
  GDBusNodeInfo* info = nullptr;
  guint registration = 0;
  guint owner = 0;
  StudyLinkHandler handler;
  gpointer data;
};

bool study_link_valid(const gchar* uri) {
  return uri != nullptr && strlen(uri) <= 256 && g_regex_match_simple(
      "^asodya-certifications://open/v1/studies/"
      "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-"
      "[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\\z", uri,
      static_cast<GRegexCompileFlags>(0), static_cast<GRegexMatchFlags>(0));
}

int study_link_forward(const gchar* uri) {
  if (!study_link_valid(uri)) return -1;
  g_autoptr(GError) error = nullptr;
  g_autoptr(GDBusConnection) bus = g_bus_get_sync(G_BUS_TYPE_SESSION, nullptr, &error);
  if (bus == nullptr) return -1;
  g_autoptr(GVariant) response = g_dbus_connection_call_sync(
      bus, kName, kPath, kInterface, "Open", g_variant_new("(s)", uri),
      G_VARIANT_TYPE("(b)"), G_DBUS_CALL_FLAGS_NONE, 2000, nullptr, &error);
  if (response == nullptr) {
    return g_error_matches(error, G_DBUS_ERROR, G_DBUS_ERROR_SERVICE_UNKNOWN) ||
                   g_error_matches(error, G_DBUS_ERROR, G_DBUS_ERROR_NAME_HAS_NO_OWNER)
               ? 0 : -1;
  }
  gboolean accepted = FALSE;
  g_variant_get(response, "(b)", &accepted);
  return accepted ? 1 : -1;
}

static void method_call(GDBusConnection*, const gchar*, const gchar*,
                        const gchar*, const gchar* method, GVariant* parameters,
                        GDBusMethodInvocation* invocation, gpointer data) {
  auto* broker = static_cast<StudyLinkBroker*>(data);
  const gchar* uri = nullptr;
  if (g_strcmp0(method, "Open") == 0) g_variant_get(parameters, "(&s)", &uri);
  const bool valid = study_link_valid(uri);
  if (valid) broker->handler(uri, broker->data);
  g_dbus_method_invocation_return_value(invocation, g_variant_new("(b)", valid));
}

StudyLinkBroker* study_link_broker_new(StudyLinkHandler handler, gpointer data) {
  auto* broker = new StudyLinkBroker();
  broker->handler = handler;
  broker->data = data;
  broker->connection = g_bus_get_sync(G_BUS_TYPE_SESSION, nullptr, nullptr);
  if (broker->connection == nullptr) {
    delete broker;
    return nullptr;
  }
  broker->info = g_dbus_node_info_new_for_xml(kXml, nullptr);
  static const GDBusInterfaceVTable table = {method_call, nullptr, nullptr, {nullptr}};
  broker->registration = g_dbus_connection_register_object(
      broker->connection, kPath, broker->info->interfaces[0], &table,
      broker, nullptr, nullptr);
  // Replacement becomes the URI receiver while rendering its first frame.
  // The previous owner remains queued, so a failed replacement restores it.
  broker->owner = g_bus_own_name_on_connection(
      broker->connection, kName,
      static_cast<GBusNameOwnerFlags>(G_BUS_NAME_OWNER_FLAGS_ALLOW_REPLACEMENT |
                                     G_BUS_NAME_OWNER_FLAGS_REPLACE),
      nullptr, nullptr, nullptr, nullptr);
  return broker;
}

void study_link_broker_free(StudyLinkBroker* broker) {
  if (broker == nullptr) return;
  g_bus_unown_name(broker->owner);
  if (broker->registration != 0)
    g_dbus_connection_unregister_object(broker->connection, broker->registration);
  g_dbus_node_info_unref(broker->info);
  g_object_unref(broker->connection);
  delete broker;
}
