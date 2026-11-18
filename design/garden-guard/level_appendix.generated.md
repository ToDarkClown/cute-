### B.1 关卡与精确波次表

以下为冻结的初始出怪数据，与 content_plan.json 同源。括号格式为敌人 ID、路号、出现秒数；路号为 0 或 1，时间相对本波开始。时间进度由 20 Hz 模型管理。初始粮食均为 4，仓库生命均为 10；进入关卡另有一格已成熟白萝卜可收。

| 关卡与场地 | 波次 | 出场队列 |
| --- | --- | --- |
| L01 / M01 | 1 | slime/路0/0s；slime/路0/6s |
| L01 / M01 | 2 | slime/路0/0s；slime/路1/5s；armadillo/路0/10s |
| L01 / M01 | 3 | armadillo/路1/0s；slime/路0/4s；slime/路1/8s；armadillo/路0/12s；armadillo/路0/16s |
| L02 / M01 | 1 | armadillo/路1/0s；slime/路0/4.5s；armadillo/路1/9s；slime/路0/13.5s；armadillo/路1/18s；slime/路0/22.5s |
| L02 / M01 | 2 | slime/路0/0s；armadillo/路1/4.4s；slime/路0/8.8s；armadillo/路1/13.2s；slime/路0/17.6s；armadillo/路1/22s；slime/路0/26.4s |
| L02 / M01 | 3 | armadillo/路1/0s；slime/路0/4.3s；armadillo/路1/8.6s；slime/路0/12.9s；armadillo/路1/17.2s；slime/路0/21.5s；armadillo/路1/25.8s；slime/路0/30.1s |
| L02 / M01 | 4 | slime/路0/0s；armadillo/路1/4.2s；slime/路0/8.4s；armadillo/路1/12.6s；slime/路0/16.8s；armadillo/路1/21s；slime/路0/25.2s；armadillo/路1/29.4s；slime/路0/33.6s |
| L03 / M01 | 1 | armadillo/路0/0s；shell_slime/路1/4.3s；slime/路0/8.6s；armadillo/路1/12.9s；shell_slime/路0/17.2s；slime/路1/21.5s |
| L03 / M01 | 2 | shell_slime/路1/0s；slime/路0/4.2s；armadillo/路1/8.4s；shell_slime/路0/12.6s；slime/路1/16.8s；armadillo/路0/21s；shell_slime/路1/25.2s |
| L03 / M01 | 3 | slime/路0/0s；armadillo/路1/4.1s；shell_slime/路0/8.2s；slime/路1/12.3s；armadillo/路0/16.4s；shell_slime/路1/20.5s；slime/路0/24.6s；armadillo/路1/28.7s |
| L03 / M01 | 4 | armadillo/路1/0s；shell_slime/路0/4s；slime/路1/8s；armadillo/路0/12s；shell_slime/路1/16s；slime/路0/20s；armadillo/路1/24s；shell_slime/路0/28s；slime/路1/32s |
| L03 / M01 | 5 | shell_slime/路0/0s；slime/路1/3.9s；armadillo/路0/7.8s；shell_slime/路1/11.7s；slime/路0/15.6s；armadillo/路1/19.5s；shell_slime/路0/23.4s；slime/路1/27.3s；armadillo/路0/31.2s；shell_slime/路1/35.1s |
| L04 / M02 | 1 | shell_slime/路1/0s；slime/路0/4.1s；armadillo/路1/8.2s；shell_slime/路0/12.3s；slime/路1/16.4s；armadillo/路0/20.5s；shell_slime/路1/24.6s |
| L04 / M02 | 2 | slime/路0/0s；armadillo/路1/4s；shell_slime/路0/8s；slime/路1/12s；armadillo/路0/16s；shell_slime/路1/20s；slime/路0/24s；armadillo/路1/28s |
| L04 / M02 | 3 | armadillo/路1/0s；shell_slime/路0/3.9s；slime/路1/7.8s；armadillo/路0/11.7s；shell_slime/路1/15.6s；slime/路0/19.5s；armadillo/路1/23.4s；shell_slime/路0/27.3s；slime/路1/31.2s |
| L04 / M02 | 4 | shell_slime/路0/0s；slime/路1/3.8s；armadillo/路0/7.6s；shell_slime/路1/11.4s；slime/路0/15.2s；armadillo/路1/19s；shell_slime/路0/22.8s；slime/路1/26.6s；armadillo/路0/30.4s；shell_slime/路1/34.2s |
| L05 / M02 | 1 | shell_slime/路0/0s；roller/路1/3.9s；slime/路0/7.8s；armadillo/路1/11.7s；shell_slime/路0/15.6s；roller/路1/19.5s；slime/路0/23.4s |
| L05 / M02 | 2 | roller/路1/0s；slime/路0/3.8s；armadillo/路1/7.6s；shell_slime/路0/11.4s；roller/路1/15.2s；slime/路0/19s；armadillo/路1/22.8s；shell_slime/路0/26.6s |
| L05 / M02 | 3 | slime/路0/0s；armadillo/路1/3.7s；shell_slime/路0/7.4s；roller/路1/11.1s；slime/路0/14.8s；armadillo/路1/18.5s；shell_slime/路0/22.2s；roller/路1/25.9s；slime/路0/29.6s |
| L05 / M02 | 4 | armadillo/路1/0s；shell_slime/路0/3.6s；roller/路1/7.2s；slime/路0/10.8s；armadillo/路1/14.4s；shell_slime/路0/18s；roller/路1/21.6s；slime/路0/25.2s；armadillo/路1/28.8s；shell_slime/路0/32.4s |
| L05 / M02 | 5 | shell_slime/路0/0s；roller/路1/3.5s；slime/路0/7s；armadillo/路1/10.5s；shell_slime/路0/14s；roller/路1/17.5s；slime/路0/21s；armadillo/路1/24.5s；shell_slime/路0/28s；roller/路1/31.5s；slime/路0/35s |
| L06 / M02 | 1 | roller/路1/0s；slime/路0/3.7s；armadillo/路1/7.4s；shell_slime/路0/11.1s；roller/路1/14.8s；slime/路0/18.5s；armadillo/路1/22.2s；shell_slime/路0/25.9s |
| L06 / M02 | 2 | slime/路0/0s；armadillo/路1/3.6s；shell_slime/路0/7.2s；roller/路1/10.8s；slime/路0/14.4s；armadillo/路1/18s；shell_slime/路0/21.6s；roller/路1/25.2s；slime/路0/28.8s |
| L06 / M02 | 3 | armadillo/路1/0s；shell_slime/路0/3.5s；roller/路1/7s；slime/路0/10.5s；armadillo/路1/14s；shell_slime/路0/17.5s；roller/路1/21s；slime/路0/24.5s；armadillo/路1/28s；shell_slime/路0/31.5s |
| L06 / M02 | 4 | shell_slime/路0/0s；roller/路1/3.4s；slime/路0/6.8s；armadillo/路1/10.2s；shell_slime/路0/13.6s；roller/路1/17s；slime/路0/20.4s；armadillo/路1/23.8s；shell_slime/路0/27.2s；roller/路1/30.6s；slime/路0/34s |
| L06 / M02 | 5 | roller/路1/0s；slime/路0/3.3s；armadillo/路1/6.6s；shell_slime/路0/9.9s；roller/路1/13.2s；slime/路0/16.5s；armadillo/路1/19.8s；shell_slime/路0/23.1s；roller/路1/26.4s；slime/路0/29.7s；armadillo/路1/33s；shell_slime/路0/36.3s |
| L06 / M02 | 6 | slime/路0/0s；armadillo/路1/3.2s；shell_slime/路0/6.4s；roller/路1/9.6s；slime/路0/12.8s；armadillo/路1/16s；shell_slime/路0/19.2s；roller/路1/22.4s；slime/路0/25.6s；armadillo/路1/28.8s；shell_slime/路0/32s；roller/路1/35.2s |
| L07 / M03 | 1 | slime/路0/0s；armadillo/路1/3.5s；shell_slime/路0/7s；roller/路1/10.5s；slime/路0/14s；armadillo/路1/17.5s；shell_slime/路0/21s；roller/路1/24.5s |
| L07 / M03 | 2 | armadillo/路1/0s；shell_slime/路0/3.4s；roller/路1/6.8s；slime/路0/10.2s；armadillo/路1/13.6s；shell_slime/路0/17s；roller/路1/20.4s；slime/路0/23.8s；armadillo/路1/27.2s |
| L07 / M03 | 3 | shell_slime/路0/0s；roller/路1/3.3s；slime/路0/6.6s；armadillo/路1/9.9s；shell_slime/路0/13.2s；roller/路1/16.5s；slime/路0/19.8s；armadillo/路1/23.1s；shell_slime/路0/26.4s；roller/路1/29.7s |
| L07 / M03 | 4 | roller/路1/0s；slime/路0/3.2s；armadillo/路1/6.4s；shell_slime/路0/9.6s；roller/路1/12.8s；slime/路0/16s；armadillo/路1/19.2s；shell_slime/路0/22.4s；roller/路1/25.6s；slime/路0/28.8s；armadillo/路1/32s |
| L07 / M03 | 5 | slime/路0/0s；armadillo/路1/3.1s；shell_slime/路0/6.2s；roller/路1/9.3s；slime/路0/12.4s；armadillo/路1/15.5s；shell_slime/路0/18.6s；roller/路1/21.7s；slime/路0/24.8s；armadillo/路1/27.9s；shell_slime/路0/31s；roller/路1/34.1s |
| L08 / M03 | 1 | armadillo/路1/0s；shell_slime/路0/3.3s；roller/路1/6.6s；slime/路0/9.9s；armadillo/路1/13.2s；shell_slime/路0/16.5s；roller/路1/19.8s；slime/路0/23.1s；armadillo/路1/26.4s |
| L08 / M03 | 2 | shell_slime/路0/0s；roller/路1/3.2s；slime/路0/6.4s；armadillo/路1/9.6s；shell_slime/路0/12.8s；roller/路1/16s；slime/路0/19.2s；armadillo/路1/22.4s；shell_slime/路0/25.6s；roller/路1/28.8s |
| L08 / M03 | 3 | roller/路1/0s；slime/路0/3.1s；armadillo/路1/6.2s；shell_slime/路0/9.3s；roller/路1/12.4s；slime/路0/15.5s；armadillo/路1/18.6s；shell_slime/路0/21.7s；roller/路1/24.8s；slime/路0/27.9s；armadillo/路1/31s |
| L08 / M03 | 4 | slime/路0/0s；armadillo/路1/3s；shell_slime/路0/6s；roller/路1/9s；slime/路0/12s；armadillo/路1/15s；shell_slime/路0/18s；roller/路1/21s；slime/路0/24s；armadillo/路1/27s；shell_slime/路0/30s；roller/路1/33s |
| L08 / M03 | 5 | armadillo/路1/0s；shell_slime/路0/2.9s；roller/路1/5.8s；slime/路0/8.7s；armadillo/路1/11.6s；shell_slime/路0/14.5s；roller/路1/17.4s；slime/路0/20.3s；armadillo/路1/23.2s；shell_slime/路0/26.1s；roller/路1/29s；slime/路0/31.9s |
| L08 / M03 | 6 | shell_slime/路0/0s；roller/路1/2.8s；slime/路0/5.6s；armadillo/路1/8.4s；shell_slime/路0/11.2s；roller/路1/14s；slime/路0/16.8s；armadillo/路1/19.6s；shell_slime/路0/22.4s；roller/路1/25.2s；slime/路0/28s；armadillo/路1/30.8s |
| L09 / M03 | 1 | shell_slime/路0/0s；roller/路1/3.1s；slime/路0/6.2s；armadillo/路1/9.3s；shell_slime/路0/12.4s；roller/路1/15.5s；slime/路0/18.6s；armadillo/路1/21.7s；shell_slime/路0/24.8s |
| L09 / M03 | 2 | roller/路1/0s；slime/路0/3s；armadillo/路1/6s；shell_slime/路0/9s；roller/路1/12s；slime/路0/15s；armadillo/路1/18s；shell_slime/路0/21s；roller/路1/24s；slime/路0/27s |
| L09 / M03 | 3 | slime/路0/0s；armadillo/路1/2.9s；shell_slime/路0/5.8s；roller/路1/8.7s；slime/路0/11.6s；armadillo/路1/14.5s；shell_slime/路0/17.4s；roller/路1/20.3s；slime/路0/23.2s；armadillo/路1/26.1s；shell_slime/路0/29s |
| L09 / M03 | 4 | armadillo/路1/0s；shell_slime/路0/2.8s；roller/路1/5.6s；slime/路0/8.4s；armadillo/路1/11.2s；shell_slime/路0/14s；roller/路1/16.8s；slime/路0/19.6s；armadillo/路1/22.4s；shell_slime/路0/25.2s；roller/路1/28s；slime/路0/30.8s |
| L09 / M03 | 5 | shell_slime/路0/0s；roller/路1/2.7s；slime/路0/5.4s；armadillo/路1/8.1s；shell_slime/路0/10.8s；roller/路1/13.5s；slime/路0/16.2s；armadillo/路1/18.9s；shell_slime/路0/21.6s；roller/路1/24.3s；slime/路0/27s；armadillo/路1/29.7s |
| L09 / M03 | 6 | roller/路1/0s；slime/路0/2.6s；armadillo/路1/5.2s；shell_slime/路0/7.8s；roller/路1/10.4s；slime/路0/13s；armadillo/路1/15.6s；shell_slime/路0/18.2s；roller/路1/20.8s；slime/路0/23.4s；armadillo/路1/26s；shell_slime/路0/28.6s |
| L09 / M03 | 7 | slime/路0/0s；armadillo/路1/2.5s；shell_slime/路0/5s；roller/路1/7.5s；slime/路0/10s；armadillo/路1/12.5s；shell_slime/路0/15s；roller/路1/17.5s；slime/路0/20s；armadillo/路1/22.5s；shell_slime/路0/25s；roller/路1/27.5s |
