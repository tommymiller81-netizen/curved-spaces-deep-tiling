//	A serial stand-in for libdispatch, for compiling the C core on Linux.
#ifndef STUB_DISPATCH_H
#define STUB_DISPATCH_H
#include <stddef.h>
#include <stdint.h>
typedef struct stub_dispatch_queue_s *dispatch_queue_t;
typedef void (^dispatch_block_t)(void);
#define DISPATCH_APPLY_AUTO				((dispatch_queue_t) 0)
#define DISPATCH_QUEUE_PRIORITY_DEFAULT	0
#define DISPATCH_QUEUE_PRIORITY_HIGH	2
#define DISPATCH_QUEUE_PRIORITY_LOW		(-2)
#define QOS_CLASS_USER_INITIATED		0x19
#define QOS_CLASS_USER_INTERACTIVE		0x21
#define QOS_CLASS_UTILITY				0x11
#define QOS_CLASS_DEFAULT				0x15
static inline dispatch_queue_t dispatch_get_global_queue(long anIdentifier, unsigned long someFlags)
{
	(void) anIdentifier; (void) someFlags;
	return (dispatch_queue_t) 0;
}
static inline void dispatch_apply(size_t anIterationCount, dispatch_queue_t aQueue, void (^aBlock)(size_t))
{
	size_t	i;
	(void) aQueue;
	for (i = 0; i < anIterationCount; i++)
		aBlock(i);
}
static inline void dispatch_async(dispatch_queue_t aQueue, dispatch_block_t aBlock)	{ (void) aQueue; aBlock(); }
static inline void dispatch_sync(dispatch_queue_t aQueue, dispatch_block_t aBlock)	{ (void) aQueue; aBlock(); }

#endif
