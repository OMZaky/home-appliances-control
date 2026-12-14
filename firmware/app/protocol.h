// ascii command parser header
#ifndef PROTOCOL_H_
#define PROTOCOL_H_

#include <stdint.h>

typedef enum
{
    CMD_LAMP,
    CMD_PLUG,
    CMD_LIMIT,
    CMD_STATUS,
    CMD_UNKNOWN
} CommandType;

typedef struct
{
    CommandType type;
    int16_t value;
} Command;

Command Protocol_Parse(const char *line);

#endif
