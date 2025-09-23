package rollback

import (
	"context"
	"fmt"
	"time"

	appsv1 "k8s.io/api/apps/v1"
	corev1 "k8s.io/api/core/v1"
	"k8s.io/apimachinery/pkg/api/errors"
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
	"k8s.io/apimachinery/pkg/types"
	"k8s.io/client-go/kubernetes"
	"k8s.io/klog/v2"
	"sigs.k8s.io/controller-runtime/pkg/client"

	nixv1alpha1 "github.com/blind3dd/flightop/api/v1alpha1"
)

// RollingUpdateStrategy implements rolling update rollback
type RollingUpdateStrategy struct {
	client     client.Client
	kubeClient kubernetes.Interface
	timeout    time.Duration
}

func (s *RollingUpdateStrategy) Rollback(ctx context.Context, component *nixv1alpha1.KubeSystemComponent, currentVersion, targetVersion string) error {
	klog.Infof("Performing rolling update rollback for component %s", component.Name)

	switch component.Type {
	case "Deployment":
		return s.rollbackDeployment(ctx, component)
	case "DaemonSet":
		return s.rollbackDaemonSet(ctx, component)
	case "StatefulSet":
		return s.rollbackStatefulSet(ctx, component)
	default:
		return fmt.Errorf("unsupported component type for rolling update: %s", component.Type)
	}
}

func (s *RollingUpdateStrategy) CanRollback(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) (bool, error) {
	// Check if the component exists and has a previous revision
	switch component.Type {
	case "Deployment":
		return s.canRollbackDeployment(ctx, component)
	case "DaemonSet":
		return s.canRollbackDaemonSet(ctx, component)
	case "StatefulSet":
		return s.canRollbackStatefulSet(ctx, component)
	default:
		return false, fmt.Errorf("unsupported component type: %s", component.Type)
	}
}

func (s *RollingUpdateStrategy) GetRollbackTime(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) time.Duration {
	// Estimate rollback time based on component type and size
	switch component.Type {
	case "Deployment":
		return 2 * time.Minute // Conservative estimate
	case "DaemonSet":
		return 5 * time.Minute // Takes longer as it affects all nodes
	case "StatefulSet":
		return 3 * time.Minute // Depends on replica count
	default:
		return 1 * time.Minute
	}
}

func (s *RollingUpdateStrategy) rollbackDeployment(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) error {
	deployment, err := s.kubeClient.AppsV1().Deployments(component.Namespace).Get(ctx, component.Name, metav1.GetOptions{})
	if err != nil {
		return fmt.Errorf("failed to get deployment: %w", err)
	}

	// Create rollback configuration
	rollbackConfig := &appsv1.DeploymentRollback{
		Name: component.Name,
		UpdatedAnnotations: map[string]string{
			"flightop.blind3dd.io/rollback": "true",
			"flightop.blind3dd.io/timestamp": time.Now().Format(time.RFC3339),
		},
	}

	// Perform rollback
	err = s.kubeClient.AppsV1().Deployments(component.Namespace).CreateRollback(ctx, rollbackConfig, metav1.CreateOptions{})
	if err != nil {
		return fmt.Errorf("failed to rollback deployment: %w", err)
	}

	// Wait for rollback to complete
	return s.waitForDeploymentRollback(ctx, component)
}

func (s *RollingUpdateStrategy) rollbackDaemonSet(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) error {
	daemonSet, err := s.kubeClient.AppsV1().DaemonSets(component.Namespace).Get(ctx, component.Name, metav1.GetOptions{})
	if err != nil {
		return fmt.Errorf("failed to get daemonset: %w", err)
	}

	// For DaemonSet, we need to update the image to previous version
	// This is a simplified approach - in practice, you'd want to track previous versions
	if daemonSet.Spec.Template.Annotations == nil {
		daemonSet.Spec.Template.Annotations = make(map[string]string)
	}
	
	daemonSet.Spec.Template.Annotations["flightop.blind3dd.io/rollback"] = "true"
	daemonSet.Spec.Template.Annotations["flightop.blind3dd.io/timestamp"] = time.Now().Format(time.RFC3339)

	_, err = s.kubeClient.AppsV1().DaemonSets(component.Namespace).Update(ctx, daemonSet, metav1.UpdateOptions{})
	if err != nil {
		return fmt.Errorf("failed to rollback daemonset: %w", err)
	}

	return s.waitForDaemonSetRollback(ctx, component)
}

func (s *RollingUpdateStrategy) rollbackStatefulSet(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) error {
	statefulSet, err := s.kubeClient.AppsV1().StatefulSets(component.Namespace).Get(ctx, component.Name, metav1.GetOptions{})
	if err != nil {
		return fmt.Errorf("failed to get statefulset: %w", err)
	}

	// Similar to DaemonSet, update annotations to trigger rollback
	if statefulSet.Spec.Template.Annotations == nil {
		statefulSet.Spec.Template.Annotations = make(map[string]string)
	}
	
	statefulSet.Spec.Template.Annotations["flightop.blind3dd.io/rollback"] = "true"
	statefulSet.Spec.Template.Annotations["flightop.blind3dd.io/timestamp"] = time.Now().Format(time.RFC3339)

	_, err = s.kubeClient.AppsV1().StatefulSets(component.Namespace).Update(ctx, statefulSet, metav1.UpdateOptions{})
	if err != nil {
		return fmt.Errorf("failed to rollback statefulset: %w", err)
	}

	return s.waitForStatefulSetRollback(ctx, component)
}

func (s *RollingUpdateStrategy) canRollbackDeployment(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) (bool, error) {
	_, err := s.kubeClient.AppsV1().Deployments(component.Namespace).Get(ctx, component.Name, metav1.GetOptions{})
	if errors.IsNotFound(err) {
		return false, fmt.Errorf("deployment not found")
	}
	if err != nil {
		return false, fmt.Errorf("failed to get deployment: %w", err)
	}
	return true, nil
}

func (s *RollingUpdateStrategy) canRollbackDaemonSet(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) (bool, error) {
	_, err := s.kubeClient.AppsV1().DaemonSets(component.Namespace).Get(ctx, component.Name, metav1.GetOptions{})
	if errors.IsNotFound(err) {
		return false, fmt.Errorf("daemonset not found")
	}
	if err != nil {
		return false, fmt.Errorf("failed to get daemonset: %w", err)
	}
	return true, nil
}

func (s *RollingUpdateStrategy) canRollbackStatefulSet(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) (bool, error) {
	_, err := s.kubeClient.AppsV1().StatefulSets(component.Namespace).Get(ctx, component.Name, metav1.GetOptions{})
	if errors.IsNotFound(err) {
		return false, fmt.Errorf("statefulset not found")
	}
	if err != nil {
		return false, fmt.Errorf("failed to get statefulset: %w", err)
	}
	return true, nil
}

func (s *RollingUpdateStrategy) waitForDeploymentRollback(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) error {
	timeout := time.After(s.timeout)
	ticker := time.NewTicker(10 * time.Second)
	defer ticker.Stop()

	for {
		select {
		case <-timeout:
			return fmt.Errorf("rollback timeout for deployment %s", component.Name)
		case <-ticker.C:
			deployment, err := s.kubeClient.AppsV1().Deployments(component.Namespace).Get(ctx, component.Name, metav1.GetOptions{})
			if err != nil {
				klog.Errorf("Failed to get deployment status: %v", err)
				continue
			}

			if deployment.Status.ReadyReplicas == deployment.Status.Replicas {
				klog.Infof("Deployment %s rollback completed", component.Name)
				return nil
			}
		}
	}
}

func (s *RollingUpdateStrategy) waitForDaemonSetRollback(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) error {
	timeout := time.After(s.timeout)
	ticker := time.NewTicker(10 * time.Second)
	defer ticker.Stop()

	for {
		select {
		case <-timeout:
			return fmt.Errorf("rollback timeout for daemonset %s", component.Name)
		case <-ticker.C:
			daemonSet, err := s.kubeClient.AppsV1().DaemonSets(component.Namespace).Get(ctx, component.Name, metav1.GetOptions{})
			if err != nil {
				klog.Errorf("Failed to get daemonset status: %v", err)
				continue
			}

			if daemonSet.Status.NumberReady == daemonSet.Status.DesiredNumberScheduled {
				klog.Infof("DaemonSet %s rollback completed", component.Name)
				return nil
			}
		}
	}
}

func (s *RollingUpdateStrategy) waitForStatefulSetRollback(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) error {
	timeout := time.After(s.timeout)
	ticker := time.NewTicker(10 * time.Second)
	defer ticker.Stop()

	for {
		select {
		case <-timeout:
			return fmt.Errorf("rollback timeout for statefulset %s", component.Name)
		case <-ticker.C:
			statefulSet, err := s.kubeClient.AppsV1().StatefulSets(component.Namespace).Get(ctx, component.Name, metav1.GetOptions{})
			if err != nil {
				klog.Errorf("Failed to get statefulset status: %v", err)
				continue
			}

			if statefulSet.Status.ReadyReplicas == statefulSet.Status.Replicas {
				klog.Infof("StatefulSet %s rollback completed", component.Name)
				return nil
			}
		}
	}
}

// BlueGreenStrategy implements blue-green rollback
type BlueGreenStrategy struct {
	client     client.Client
	kubeClient kubernetes.Interface
	timeout    time.Duration
}

func (s *BlueGreenStrategy) Rollback(ctx context.Context, component *nixv1alpha1.KubeSystemComponent, currentVersion, targetVersion string) error {
	klog.Infof("Performing blue-green rollback for component %s", component.Name)
	// Implementation for blue-green rollback
	return fmt.Errorf("blue-green rollback not implemented yet")
}

func (s *BlueGreenStrategy) CanRollback(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) (bool, error) {
	// Check if blue-green setup exists
	return false, fmt.Errorf("blue-green rollback not implemented yet")
}

func (s *BlueGreenStrategy) GetRollbackTime(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) time.Duration {
	return 1 * time.Minute // Blue-green rollbacks are typically fast
}

// CanaryStrategy implements canary rollback
type CanaryStrategy struct {
	client     client.Client
	kubeClient kubernetes.Interface
	timeout    time.Duration
}

func (s *CanaryStrategy) Rollback(ctx context.Context, component *nixv1alpha1.KubeSystemComponent, currentVersion, targetVersion string) error {
	klog.Infof("Performing canary rollback for component %s", component.Name)
	// Implementation for canary rollback
	return fmt.Errorf("canary rollback not implemented yet")
}

func (s *CanaryStrategy) CanRollback(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) (bool, error) {
	// Check if canary setup exists
	return false, fmt.Errorf("canary rollback not implemented yet")
}

func (s *CanaryStrategy) GetRollbackTime(ctx context.Context, component *nixv1alpha1.KubeSystemComponent) time.Duration {
	return 30 * time.Second // Canary rollbacks are very fast
}
