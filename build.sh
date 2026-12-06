#!/bin/bash

set -e -x

docker build --pull -t wadey/gluetun-patched:pia-portforward-hostname-tls .
