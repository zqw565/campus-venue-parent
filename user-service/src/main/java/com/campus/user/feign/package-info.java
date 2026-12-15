/**
 * 用户服务不调用其他业务服务，因此没有出站 Feign 客户端。
 * 保留独立 feign 包以保持各业务服务分层目录一致。
 */
package com.campus.user.feign;
