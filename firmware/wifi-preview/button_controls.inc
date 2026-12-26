/* Included in main.c after toggle_recording(). */
#include "nvs.h"

enum { BUTTON_DISABLED, BUTTON_CAPTURE, BUTTON_MODE, BUTTON_CALIBRATE };
static const gpio_num_t button_pins[] = {GPIO_NUM_4, GPIO_NUM_5, GPIO_NUM_6};
static portMUX_TYPE button_lock = portMUX_INITIALIZER_UNLOCKED;
static uint8_t button_actions[3] = {BUTTON_CAPTURE, BUTTON_MODE, BUTTON_CALIBRATE};
static uint32_t button_ack;
static const char *button_result = "";
static unsigned mode_events;
static int last_mode_gpio;
static bool serial_button_request;

static void button_controls_request_serial(void)
{
    if (!HAS_SPEAKER) return;
    portENTER_CRITICAL(&button_lock);
    serial_button_request = true;
    portEXIT_CRITICAL(&button_lock);
}

static void button_controls_status(cJSON *root)
{
    uint8_t actions[3];
    portENTER_CRITICAL(&button_lock);
    memcpy(actions, button_actions, sizeof(actions));
    const uint32_t ack = button_ack;
    const char *result = button_result;
    const unsigned events = mode_events;
    const int gpio = last_mode_gpio;
    portEXIT_CRITICAL(&button_lock);
    int values[] = {actions[0], actions[1], actions[2]};
    cJSON_AddItemToObject(root, "buttons", cJSON_CreateIntArray(values, 3));
    cJSON_AddNumberToObject(root, "button_ack", ack);
    cJSON_AddStringToObject(root, "button_result", result);
    cJSON_AddNumberToObject(root, "button_version", 2);
    cJSON_AddNumberToObject(root, "mode_events", events);
    cJSON_AddNumberToObject(root, "mode_gpio", gpio);
}

static void handle_phone_button_command(void)
{
    char message[96];
    if (!wifi_preview_read_control(message, sizeof(message)))
        return;
    uint32_t request;
    unsigned action, map[3];
    uint64_t session;
    int end = 0;
    const char *result = "invalid";
    if (sscanf(message, "GCT1 %" SCNx32, &request) != 1 || !request || request == button_ack)
        return;
    if (sscanf(message, "GCT1 %" SCNx32 " capture %u %" SCNx64 "%n",
               &request, &action, &session, &end) == 3 && !message[end] && action <= 1) {
        portENTER_CRITICAL(&s_capture_lock);
        const bool recording = s_busy && !s_stop_requested_us;
        const bool busy = s_busy;
        const uint64_t current_session = s_capture_session;
        portEXIT_CRITICAL(&s_capture_lock);
        if (session != current_session || (action ? busy : !recording)) {
            result = "changed";
        } else if (action) {
            toggle_recording();
            result = glove_recording_active() ? "ok" : "rejected";
        } else {
            request_recording_stop();
            result = "ok";
        }
    } else if (sscanf(message, "GCT1 %" SCNx32 " mapping %u %u %u%n",
                      &request, &map[0], &map[1], &map[2], &end) == 4 && !message[end] &&
               map[0] <= BUTTON_CALIBRATE && map[1] <= BUTTON_CALIBRATE && map[2] <= BUTTON_CALIBRATE) {
        const uint8_t actions[] = {map[0], map[1], map[2]};
        nvs_handle_t storage;
        result = "storage";
        if (nvs_open("glove_buttons", NVS_READWRITE, &storage) == ESP_OK) {
            if (nvs_set_blob(storage, "mapping", actions, sizeof(actions)) == ESP_OK &&
                nvs_commit(storage) == ESP_OK) {
                portENTER_CRITICAL(&button_lock);
                memcpy(button_actions, actions, sizeof(actions));
                portEXIT_CRITICAL(&button_lock);
                result = "ok";
            }
            nvs_close(storage);
        }
    }
    portENTER_CRITICAL(&button_lock);
    button_ack = request;
    button_result = result;
    portEXIT_CRITICAL(&button_lock);
}

static void button_task(void *unused)
{
    (void)unused;
    if (!HAS_SPEAKER) { vTaskDelete(NULL); return; }
    nvs_handle_t storage;
    if (nvs_open("glove_buttons", NVS_READONLY, &storage) == ESP_OK) {
        uint8_t actions[3];
        size_t size = sizeof(actions);
        if (nvs_get_blob(storage, "mapping", actions, &size) == ESP_OK && size == sizeof(actions) &&
            actions[0] <= BUTTON_CALIBRATE && actions[1] <= BUTTON_CALIBRATE && actions[2] <= BUTTON_CALIBRATE) {
            portENTER_CRITICAL(&button_lock);
            memcpy(button_actions, actions, sizeof(actions));
            portEXIT_CRITICAL(&button_lock);
        }
        nvs_close(storage);
    }
    gpio_config_t config = {.pin_bit_mask = (1ULL << 4) | (1ULL << 5) | (1ULL << 6),
                            .mode = GPIO_MODE_INPUT, .pull_up_en = GPIO_PULLUP_ENABLE};
    ESP_ERROR_CHECK(gpio_config(&config));
    int stable[3] = {1, 1, 1}, last[3] = {1, 1, 1}, count[3] = {0};
    for (;;) {
        handle_phone_button_command();
        portENTER_CRITICAL(&button_lock);
        const bool serial_press = serial_button_request;
        serial_button_request = false;
        portEXIT_CRITICAL(&button_lock);
        if (serial_press) toggle_recording();
        bool capture_pressed = false;
        for (size_t i = 0; i < 3; ++i) {
            const int level = gpio_get_level(button_pins[i]);
            if (level != last[i]) count[i] = 0;
            last[i] = level;
            if (count[i] < 3) ++count[i];
            if (count[i] < 3 || stable[i] == level) continue;
            stable[i] = level;
            if (level) continue;
            if (button_actions[i] == BUTTON_CAPTURE) capture_pressed = true;
            if (button_actions[i] == BUTTON_MODE || button_actions[i] == BUTTON_CALIBRATE) {
                portENTER_CRITICAL(&button_lock);
                ++mode_events;
                last_mode_gpio = button_pins[i];
                portEXIT_CRITICAL(&button_lock);
            }
        }
        if (capture_pressed) toggle_recording();
        vTaskDelay(pdMS_TO_TICKS(20));
    }
}
