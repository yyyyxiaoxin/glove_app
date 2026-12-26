/* Inserted into the model task in main.c by install.ps1. */
static cJSON *preview_result;
static uint64_t preview_result_session;

static void wifi_preview_remember_result(const cJSON *result, const char *session, int64_t latency_ms)
{
    cJSON *copy = cJSON_CreateObject();
    if (!copy) return;
    const char *fields[] = {"text", "selected_words", "word_confidences", "word_alternatives", "timing", "message"};
    for (size_t i = 0; i < sizeof(fields) / sizeof(*fields); ++i) {
        const cJSON *item = cJSON_GetObjectItemCaseSensitive(result, fields[i]);
        if (item) cJSON_AddItemToObject(copy, fields[i], cJSON_Duplicate(item, true));
    }
    cJSON_AddNumberToObject(copy, "latency_ms", latency_ms);
    cJSON_Delete(preview_result);
    preview_result = copy;
    preview_result_session = strtoull(session, NULL, 16);
}

static void wifi_preview_publish_cloud(int64_t now, uint64_t session, bool busy, bool ready, bool immediate)
{
    static int64_t sent;
    if (!immediate && now - sent < 350000) return;
    sent = now;
    cJSON *root = cJSON_CreateObject();
    if (!root) return;
    char id[17];
    snprintf(id, sizeof(id), "%016" PRIx64, session);
    cJSON_AddStringToObject(root, "session", id);
    cJSON_AddStringToObject(root, "phase", s_phase);
    cJSON_AddStringToObject(root, "error", s_error);
    cJSON_AddBoolToObject(root, "ready", ready);
    cJSON_AddBoolToObject(root, "busy", busy);
    if (preview_result && preview_result_session == session)
        cJSON_AddItemReferenceToObject(root, "result", preview_result);
    char *json = cJSON_PrintUnformatted(root);
    // Drop optional details before sacrificing the selected words and scores.
    if (json && strlen(json) > 1300 && preview_result_session == session) {
        cJSON_DeleteItemFromObjectCaseSensitive(root, "result");
        cJSON *compact = cJSON_Duplicate(preview_result, true);
        if (compact) {
            cJSON_DeleteItemFromObjectCaseSensitive(compact, "timing");
            cJSON_DeleteItemFromObjectCaseSensitive(compact, "word_alternatives");
            cJSON_AddItemToObject(root, "result", compact);
            cJSON_free(json);
            json = cJSON_PrintUnformatted(root);
        }
    }
    if (json && strlen(json) > 1300) {
        cJSON_free(json);
        cJSON_DeleteItemFromObjectCaseSensitive(root, "result");
        cJSON *brief = cJSON_CreateObject();
        if (brief) {
            const cJSON *sentence = cJSON_GetObjectItemCaseSensitive(preview_result, "text");
            if (sentence) cJSON_AddItemToObject(brief, "text", cJSON_Duplicate(sentence, true));
            const cJSON *latency = cJSON_GetObjectItemCaseSensitive(preview_result, "latency_ms");
            if (latency) cJSON_AddItemToObject(brief, "latency_ms", cJSON_Duplicate(latency, true));
            cJSON_AddItemToObject(root, "result", brief);
        }
        json = cJSON_PrintUnformatted(root);
    }
    wifi_preview_cloud(json);
    cJSON_free(json);
    cJSON_Delete(root);
}
