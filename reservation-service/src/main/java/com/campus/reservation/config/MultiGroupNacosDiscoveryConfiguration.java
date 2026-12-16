package com.campus.reservation.config;

import com.alibaba.cloud.nacos.NacosDiscoveryProperties;
import com.alibaba.cloud.nacos.NacosServiceInstance;
import com.alibaba.cloud.nacos.NacosServiceManager;
import com.alibaba.cloud.nacos.discovery.NacosDiscoveryClient;
import com.alibaba.cloud.nacos.discovery.NacosServiceDiscovery;
import com.alibaba.nacos.api.exception.NacosException;
import com.alibaba.nacos.api.naming.pojo.Instance;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.cloud.client.ServiceInstance;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;

@Configuration
public class MultiGroupNacosDiscoveryConfiguration {

    @Bean
    public NacosDiscoveryClient multiGroupNacosDiscoveryClient(
            NacosServiceDiscovery serviceDiscovery,
            NacosServiceManager serviceManager,
            NacosDiscoveryProperties discoveryProperties,
            @Value("${nacos.discovery.groups:}") String groupsValue) {
        List<String> groups = parseGroups(groupsValue, discoveryProperties.getGroup());
        return new MultiGroupNacosDiscoveryClient(serviceDiscovery, serviceManager, groups);
    }

    private static List<String> parseGroups(String groupsValue, String fallback) {
        List<String> groups = Arrays.stream(groupsValue.split(","))
                .map(String::trim)
                .filter(group -> !group.isEmpty())
                .distinct()
                .collect(Collectors.toList());
        if (groups.isEmpty()) {
            groups = new ArrayList<>();
            groups.add(fallback);
        }
        return groups;
    }

    static class MultiGroupNacosDiscoveryClient extends NacosDiscoveryClient {

        private static final Logger log =
                LoggerFactory.getLogger(MultiGroupNacosDiscoveryClient.class);

        private final NacosServiceManager serviceManager;
        private final List<String> groups;

        MultiGroupNacosDiscoveryClient(
                NacosServiceDiscovery serviceDiscovery,
                NacosServiceManager serviceManager,
                List<String> groups) {
            super(serviceDiscovery);
            this.serviceManager = serviceManager;
            this.groups = Collections.unmodifiableList(new ArrayList<>(groups));
        }

        @Override
        public String description() {
            return "Nacos multi-group discovery client " + groups;
        }

        @Override
        public List<ServiceInstance> getInstances(String serviceId) {
            List<ServiceInstance> result = new ArrayList<>();
            Set<String> seen = new LinkedHashSet<>();
            for (String group : groups) {
                try {
                    List<Instance> instances = serviceManager.getNamingService()
                            .selectInstances(serviceId, group, true);
                    if (instances == null) {
                        continue;
                    }
                    for (Instance instance : instances) {
                        String key = instance.getIp() + ":" + instance.getPort();
                        if (!seen.add(key)) {
                            continue;
                        }
                        result.add(toServiceInstance(serviceId, instance));
                    }
                } catch (NacosException ex) {
                    log.warn("Failed to discover service {} in Nacos group {}",
                            serviceId, group, ex);
                }
            }
            return result;
        }

        @Override
        public List<String> getServices() {
            Set<String> services = new LinkedHashSet<>();
            for (String group : groups) {
                try {
                    List<String> names = serviceManager.getNamingService()
                            .getServicesOfServer(1, Integer.MAX_VALUE, group)
                            .getData();
                    if (names != null) {
                        services.addAll(names);
                    }
                } catch (NacosException ex) {
                    log.warn("Failed to list services in Nacos group {}", group, ex);
                }
            }
            return new ArrayList<>(services);
        }

        private ServiceInstance toServiceInstance(String serviceId, Instance instance) {
            NacosServiceInstance serviceInstance = new NacosServiceInstance();
            serviceInstance.setServiceId(serviceId);
            serviceInstance.setInstanceId(instance.getInstanceId());
            serviceInstance.setHost(instance.getIp());
            serviceInstance.setPort(instance.getPort());
            serviceInstance.setSecure(false);
            serviceInstance.setMetadata(instance.getMetadata() == null
                    ? Collections.emptyMap()
                    : instance.getMetadata());
            return serviceInstance;
        }
    }
}
