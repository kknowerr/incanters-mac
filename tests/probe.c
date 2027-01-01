#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <vulkan/vulkan.h>

static void check(VkResult result, const char *operation) {
    if (result != VK_SUCCESS) {
        fprintf(stderr, "%s returned %d\n", operation, result);
        exit(1);
    }
}
static void print_version(const char *label, uint32_t value) {
    printf("%s=%u.%u.%u\n", label, VK_API_VERSION_MAJOR(value),
           VK_API_VERSION_MINOR(value), VK_API_VERSION_PATCH(value));
}
static void test_compute(VkPhysicalDevice physical, const char *path) {
    float priority = 1;
    VkDeviceQueueCreateInfo queue_info = {
        .sType = VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO,
        .queueFamilyIndex = 0,
        .queueCount = 1,
        .pQueuePriorities = &priority
    };
    VkPhysicalDeviceMaintenance4Features maintenance = {
        .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_MAINTENANCE_4_FEATURES,
        .maintenance4 = VK_TRUE
    };
    VkPhysicalDeviceZeroInitializeWorkgroupMemoryFeatures zero = {
        .sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_ZERO_INITIALIZE_WORKGROUP_MEMORY_FEATURES,
        .pNext = &maintenance,
        .shaderZeroInitializeWorkgroupMemory = strncmp(path, "zero-init", 9) == 0
    };
    const char *extension = "VK_KHR_portability_subset";
    VkDeviceCreateInfo device_info = {
        .sType = VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO,
        .pNext = strcmp(path, "control-vulkan-1.2.spv") == 0 ? NULL : &zero,
        .queueCreateInfoCount = 1,
        .pQueueCreateInfos = &queue_info,
        .enabledExtensionCount = 1,
        .ppEnabledExtensionNames = &extension
    };
    VkDevice device;
    check(vkCreateDevice(physical, &device_info, NULL, &device), "vkCreateDevice");
    FILE *shader_file = fopen(path, "rb");
    if (!shader_file) {
        perror(path);
        exit(1);
    }
    uint32_t code[512];
    size_t words = fread(code, sizeof(code[0]), 512, shader_file);
    fclose(shader_file);
    VkShaderModuleCreateInfo shader_info = {
        .sType = VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO,
        .codeSize = words * sizeof(code[0]),
        .pCode = code
    };
    VkShaderModule shader;
    check(vkCreateShaderModule(device, &shader_info, NULL, &shader), "vkCreateShaderModule");
    VkPipelineLayoutCreateInfo layout_info = {
        .sType = VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO
    };
    VkPipelineLayout layout;
    check(vkCreatePipelineLayout(device, &layout_info, NULL, &layout), "vkCreatePipelineLayout");
    VkComputePipelineCreateInfo pipeline_info = {
        .sType = VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO,
        .stage = {
            .sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO,
            .stage = VK_SHADER_STAGE_COMPUTE_BIT,
            .module = shader,
            .pName = "main"
        },
        .layout = layout
    };
    VkPipeline pipeline;
    check(vkCreateComputePipelines(device, VK_NULL_HANDLE, 1, &pipeline_info, NULL, &pipeline),
          "vkCreateComputePipelines");
    printf("compute_pipeline=%s compiled\n", path);
    vkDestroyPipeline(device, pipeline, NULL);
    vkDestroyPipelineLayout(device, layout, NULL);
    vkDestroyShaderModule(device, shader, NULL);
    vkDestroyDevice(device, NULL);
}
int main(int argc, char **argv) {
    uint32_t version = 0;
    check(vkEnumerateInstanceVersion(&version), "vkEnumerateInstanceVersion");
    print_version("instance_api", version);
    uint32_t instance_extension_count;
    check(vkEnumerateInstanceExtensionProperties(NULL, &instance_extension_count, NULL),
          "vkEnumerateInstanceExtensionProperties");
    VkExtensionProperties *instance_extensions = calloc(instance_extension_count, sizeof(*instance_extensions));
    check(vkEnumerateInstanceExtensionProperties(NULL, &instance_extension_count, instance_extensions),
          "vkEnumerateInstanceExtensionProperties");
    for (uint32_t i = 0; i < instance_extension_count; ++i)
        if (strstr(instance_extensions[i].extensionName, "surface"))
            printf("instance_extension=%s\n", instance_extensions[i].extensionName);
    free(instance_extensions);
    VkApplicationInfo application = {
        .sType = VK_STRUCTURE_TYPE_APPLICATION_INFO,
        .pApplicationName = "Standalone Vulkan probe",
        .apiVersion = version
    };
    VkInstanceCreateInfo instance_info = {
        .sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO,
        .flags = VK_INSTANCE_CREATE_ENUMERATE_PORTABILITY_BIT_KHR,
        .pApplicationInfo = &application,
    };
    VkInstance instance;
    check(vkCreateInstance(&instance_info, NULL, &instance), "vkCreateInstance");
    uint32_t count;
    check(vkEnumeratePhysicalDevices(instance, &count, NULL), "vkEnumeratePhysicalDevices");
    VkPhysicalDevice *devices = calloc(count, sizeof(*devices));
    check(vkEnumeratePhysicalDevices(instance, &count, devices), "vkEnumeratePhysicalDevices");
    const char *wanted[] = {
        "VK_KHR_zero_initialize_workgroup_memory",
        "VK_KHR_swapchain",
        "VK_EXT_robustness2", "VK_KHR_robustness2",
        "VK_EXT_image_robustness", "VK_EXT_pipeline_robustness",
        "VK_KHR_pipeline_robustness", "VK_KHR_portability_subset"
    };
    for (uint32_t device_index = 0; device_index < count; ++device_index) {
        VkPhysicalDevice device = devices[device_index];
        VkPhysicalDeviceProperties properties;
        vkGetPhysicalDeviceProperties(device, &properties);
        printf("device=%s\n", properties.deviceName);
        print_version("device_api", properties.apiVersion);
        print_version("driver_version", properties.driverVersion);
        VkPhysicalDeviceFeatures features;
        vkGetPhysicalDeviceFeatures(device, &features);
        printf("robustBufferAccess=%u\n", features.robustBufferAccess);
        uint32_t extension_count;
        check(vkEnumerateDeviceExtensionProperties(device, NULL, &extension_count, NULL),
              "vkEnumerateDeviceExtensionProperties");
        VkExtensionProperties *extensions = calloc(extension_count, sizeof(*extensions));
        check(vkEnumerateDeviceExtensionProperties(device, NULL, &extension_count, extensions),
              "vkEnumerateDeviceExtensionProperties");
        printf("device_extension_count=%u\n", extension_count);
        for (size_t target = 0; target < sizeof(wanted) / sizeof(*wanted); ++target) {
            int found = 0;
            for (uint32_t i = 0; i < extension_count; ++i)
                found |= strcmp(wanted[target], extensions[i].extensionName) == 0;
            printf("%s=%s\n", wanted[target], found ? "yes" : "no");
        }
        free(extensions);
        if (argc > 1) test_compute(device, argv[1]);
    }
    free(devices);
    vkDestroyInstance(instance, NULL);
    return count ? 0 : 1;
}
