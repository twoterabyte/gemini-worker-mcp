package main

/*
#cgo darwin LDFLAGS: -framework CoreFoundation -framework Security -lresolv
#include <stdlib.h>
*/
import "C"

import (
	"context"
	"fmt"
	"path/filepath"
	"sync"
	"time"
	"unsafe"

	"github.com/fatedier/frp/client"
	"github.com/fatedier/frp/pkg/config"
	"github.com/fatedier/frp/pkg/config/source"
	v1 "github.com/fatedier/frp/pkg/config/v1"
	"github.com/fatedier/frp/pkg/config/v1/validation"
	"github.com/fatedier/frp/pkg/policy/security"
	"github.com/fatedier/frp/pkg/util/log"
)

var (
	mu      sync.Mutex
	svr     *client.Service
	cancel  context.CancelFunc
	running bool
	lastErr string
)

func setErr(err error) {
	if err == nil {
		lastErr = ""
		return
	}
	lastErr = err.Error()
}

func startFromFile(cfgFilePath string) error {
	result, err := config.LoadClientConfigResult(cfgFilePath, true)
	if err != nil {
		return err
	}

	configSource := source.NewConfigSource()
	if err := configSource.ReplaceAll(result.Proxies, result.Visitors); err != nil {
		return fmt.Errorf("failed to set config source: %w", err)
	}

	var storeSource *source.StoreSource
	if result.Common.Store.IsEnabled() {
		storePath := result.Common.Store.Path
		if storePath != "" && cfgFilePath != "" && !filepath.IsAbs(storePath) {
			storePath = filepath.Join(filepath.Dir(cfgFilePath), storePath)
		}
		s, err := source.NewStoreSource(source.StoreSourceConfig{Path: storePath})
		if err != nil {
			return fmt.Errorf("failed to create store source: %w", err)
		}
		storeSource = s
	}

	aggregator := source.NewAggregator(configSource)
	if storeSource != nil {
		aggregator.SetStoreSource(storeSource)
	}

	proxyCfgs, visitorCfgs, err := aggregator.Load()
	if err != nil {
		return fmt.Errorf("failed to load config from sources: %w", err)
	}
	proxyCfgs, visitorCfgs = config.FilterClientConfigurers(result.Common, proxyCfgs, visitorCfgs)
	proxyCfgs = config.CompleteProxyConfigurers(proxyCfgs)
	visitorCfgs = config.CompleteVisitorConfigurers(visitorCfgs)

	unsafeFeatures := security.NewUnsafeFeatures(nil)
	if _, err := validation.ValidateAllClientConfig(result.Common, proxyCfgs, visitorCfgs, unsafeFeatures); err != nil {
		return err
	}

	return startService(result.Common, aggregator, unsafeFeatures, cfgFilePath)
}

func startService(
	cfg *v1.ClientCommonConfig,
	aggregator *source.Aggregator,
	unsafeFeatures *security.UnsafeFeatures,
	cfgFile string,
) error {
	log.InitLogger(cfg.Log.To, cfg.Log.Level, int(cfg.Log.MaxDays), true)

	service, err := client.NewService(client.ServiceOptions{
		Common:                 cfg,
		ConfigSourceAggregator: aggregator,
		UnsafeFeatures:         unsafeFeatures,
		ConfigFilePath:         cfgFile,
	})
	if err != nil {
		return err
	}

	ctx, stop := context.WithCancel(context.Background())
	svr = service
	cancel = stop
	running = true
	lastErr = ""

	go func() {
		err := service.Run(ctx)
		mu.Lock()
		defer mu.Unlock()
		if svr == service {
			running = false
			svr = nil
			cancel = nil
			if err != nil && ctx.Err() == nil {
				lastErr = err.Error()
			}
		}
	}()
	return nil
}

func stopLocked() {
	if cancel != nil {
		cancel()
	}
	if svr != nil {
		svr.GracefulClose(500 * time.Millisecond)
		svr.Close()
	}
	svr = nil
	cancel = nil
	running = false
}

//export GWFrpStart
func GWFrpStart(configPath *C.char) *C.char {
	mu.Lock()
	defer mu.Unlock()
	stopLocked()
	if configPath == nil {
		setErr(fmt.Errorf("missing frp config path"))
		return C.CString(lastErr)
	}
	if err := startFromFile(C.GoString(configPath)); err != nil {
		setErr(err)
		stopLocked()
		return C.CString(lastErr)
	}
	return nil
}

//export GWFrpStop
func GWFrpStop() {
	mu.Lock()
	defer mu.Unlock()
	stopLocked()
}

//export GWFrpRunning
func GWFrpRunning() C.int {
	mu.Lock()
	defer mu.Unlock()
	if running {
		return 1
	}
	return 0
}

//export GWFrpLastError
func GWFrpLastError() *C.char {
	mu.Lock()
	defer mu.Unlock()
	if lastErr == "" {
		return nil
	}
	return C.CString(lastErr)
}

//export GWFrpFree
func GWFrpFree(p *C.char) {
	if p != nil {
		C.free(unsafe.Pointer(p))
	}
}

func main() {}
