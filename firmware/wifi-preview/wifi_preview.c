#include "wifi_preview.h"
#include "glove_identity.h"
#include "validation_upload.h"

#include <errno.h>
#include <inttypes.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#include "esp_log.h"
#include "esp_netif.h"
#include "esp_random.h"
#include "freertos/FreeRTOS.h"
#include "freertos/queue.h"
#include "freertos/task.h"
#include "lwip/sockets.h"

#define PREVIEW_PORT 48150
#define CONTROL_PORT 48151

static QueueHandle_t frames;
static const char *TAG = "wifi_preview";

static void preview_task(void *unused)
{
    (void)unused;
    esp_netif_t *sta = esp_netif_get_handle_from_ifkey("WIFI_STA_DEF");
    char session[17];
    snprintf(session, sizeof(session), "preview-%08" PRIx32, esp_random());
    int fd = -1;
    uint8_t packet[GLOVE_GIM1_MAX_HEADER_BYTES + GLOVE_GIM1_FRAME_BYTES];
    imu_frame_t frame;
    while (xQueueReceive(frames, &frame, portMAX_DELAY) == pdTRUE) {
        esp_netif_ip_info_t address;
        if (!sta || esp_netif_get_ip_info(sta, &address) != ESP_OK
            || !address.ip.addr || !address.gw.addr || !esp_netif_is_netif_up(sta)) {
            if (fd >= 0) {
                close(fd);
                fd = -1;
            }
            continue;
        }
        if (fd < 0) {
            fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
            if (fd < 0)
                continue;
            ESP_LOGI(TAG, "WIFI_PREVIEW hand=%s gateway=" IPSTR " port=%d",
                     GLOVE_HAND_NAME, IP2STR(&address.gw), PREVIEW_PORT);
        }
        const struct sockaddr_in target = {
            .sin_family = AF_INET, .sin_port = htons(PREVIEW_PORT),
            .sin_addr.s_addr = address.gw.addr,
        };
        const size_t length = glove_gim1_encode(packet, GLOVE_HAND_ID == GLOVE_HAND_ID_RIGHT,
                                               &frame, 1, session);
        if (sendto(fd, packet, length, MSG_DONTWAIT,
                   (const struct sockaddr *)&target, sizeof(target)) < 0
            && errno != EAGAIN && errno != EWOULDBLOCK && errno != ENOMEM) {
            close(fd);
            fd = -1;
        }
    }
    vTaskDelete(NULL);
}

esp_err_t wifi_preview_init(void)
{
    if (frames)
        return ESP_OK;
    frames = xQueueCreate(1, sizeof(imu_frame_t));
    if (!frames)
        return ESP_ERR_NO_MEM;
    if (xTaskCreate(preview_task, "wifi_preview", 4096, NULL, 3, NULL) != pdPASS) {
        vQueueDelete(frames);
        frames = NULL;
        return ESP_ERR_NO_MEM;
    }
    return ESP_OK;
}

void wifi_preview_push(const imu_frame_t *frame)
{
    if (frames && frame->sync_valid && frame->scheduled_us >= 0)
        xQueueOverwrite(frames, frame);
}

void wifi_preview_cloud(const char *json)
{
    if (!frames || !json || strlen(json) > 1300)
        return;
    esp_netif_t *sta = esp_netif_get_handle_from_ifkey("WIFI_STA_DEF");
    esp_netif_ip_info_t address;
    if (!sta || !esp_netif_is_netif_up(sta) ||
        esp_netif_get_ip_info(sta, &address) != ESP_OK || !address.gw.addr)
        return;
    const int fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
    if (fd < 0)
        return;
    const struct sockaddr_in target = {
        .sin_family = AF_INET, .sin_port = htons(PREVIEW_PORT),
        .sin_addr.s_addr = address.gw.addr,
    };
    struct iovec chunks[] = {{.iov_base = "GCL1", .iov_len = 4},
                            {.iov_base = (void *)json, .iov_len = strlen(json)}};
    struct msghdr packet = {.msg_name = (void *)&target, .msg_namelen = sizeof(target),
                             .msg_iov = chunks, .msg_iovlen = 2};
    sendmsg(fd, &packet, MSG_DONTWAIT);
    close(fd);
}

bool wifi_preview_read_control(char *message, size_t capacity)
{
    static int fd = -1;
    esp_netif_t *sta = esp_netif_get_handle_from_ifkey("WIFI_STA_DEF");
    esp_netif_ip_info_t ip;
    if (!sta || !esp_netif_is_netif_up(sta) ||
        esp_netif_get_ip_info(sta, &ip) != ESP_OK || !ip.gw.addr) {
        if (fd >= 0) close(fd);
        fd = -1;
        return false;
    }
    if (fd < 0) {
        fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
        if (fd < 0) return false;
        const struct sockaddr_in local = {.sin_family = AF_INET, .sin_port = htons(CONTROL_PORT)};
        if (bind(fd, (const struct sockaddr *)&local, sizeof(local)) < 0) {
            close(fd);
            fd = -1;
            return false;
        }
    }
    struct sockaddr_in sender;
    socklen_t length = sizeof(sender);
    const int received = recvfrom(fd, message, capacity - 1, MSG_DONTWAIT,
                                  (struct sockaddr *)&sender, &length);
    if (received <= 0 || (size_t)received >= capacity - 1 ||
        sender.sin_addr.s_addr != ip.gw.addr || sender.sin_port != htons(PREVIEW_PORT))
        return false;
    message[received] = '\0';
    return !memchr(message, '\0', received);
}
