#ifndef CERTIFICATIONS_STUDY_LINK_BROKER_H_
#define CERTIFICATIONS_STUDY_LINK_BROKER_H_

#include <gio/gio.h>

// URI-only routing is separate from GApplication instance ownership. An updater
// must launch a replacement process while its previous process is still alive.
using StudyLinkHandler = void (*)(const gchar* uri, gpointer user_data);
bool study_link_valid(const gchar* uri);
// 1 = forwarded, 0 = no receiver, -1 = invalid or unavailable.
int study_link_forward(const gchar* uri);
struct StudyLinkBroker;
StudyLinkBroker* study_link_broker_new(StudyLinkHandler handler, gpointer data);
void study_link_broker_free(StudyLinkBroker* broker);

#endif
