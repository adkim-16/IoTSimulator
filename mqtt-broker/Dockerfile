# Use the official Eclipse Mosquitto image
FROM eclipse-mosquitto:2.0

# Optional: add your custom mosquitto.conf if needed
COPY mosquitto.conf /mosquitto.conf
COPY passwords /passwords
COPY acl /acl
COPY data /data/

EXPOSE 1883

# Start Mosquitto
CMD ["/usr/sbin/mosquitto", "-c", "/mosquitto.conf"]