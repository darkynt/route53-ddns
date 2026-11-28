'use strict'

const getIp = require('./lib/getip')
const mergedConf = require('./lib/mergeconf')
const updateIP = require('./lib/updateip')
var lastIp

console.log("Okay")
const checkAndUpdate = () => {
  getIp()
    .then(ip => {
      if (ip === lastIp) return
      return updateIP(mergedConf, ip)
        .then(() => { lastIp = ip })
    })
    .catch(er => console.error('Failed to check/update IP:', er.message || er))
}
const msUpdateFrequency = parseInt((mergedConf['TTL'] || 300), 10) * 1000
checkAndUpdate()
setInterval(checkAndUpdate, msUpdateFrequency)
